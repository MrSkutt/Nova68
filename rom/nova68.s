; Nova 68 – system-ROM
;
; Startar maskinen, sätter upp vektortabellen i RAM, en textskärm i läge 1
; (640 × 360, 80 × 45 tecken) och erbjuder ett API via TRAP #1 med
; funktionsnumret i D0. Om värden har ett startprogram laddas och körs det.
; Se docs/rom.md.
;
; Bygg:  rmac -fr -m68040 -i../sdk -o nova68.rom nova68.s
;   (eller vasmm68k_mot -Fbin -m68040 -quiet -I../sdk -o nova68.rom nova68.s)

        include "hardware.i"

ROM_VERSION     equ     $00000001       ; 0.1 (övre word = huvudversion, nedre = delversion)

; --- RAM som ROM:en använder ------------------------------------------------

SUPER_STACK     equ     $00010000       ; supervisor-stacken växer nedåt härifrån
TEXT_SCREEN     equ     $00010000       ; textskärmens framebuffer (230 400 byte)
FREE_RAM        equ     $00100000       ; första adress som ROM:en inte använder
PROGRAM_BASE    equ     FREE_RAM        ; program laddas hit
PROGRAM_STACK   equ     RAM_SIZE        ; programmets stack växer nedåt från RAM:ets slut
STACK_RESERVE   equ     $00100000       ; 1 MB som programmet inte får fylla

SCREEN_W        equ     640
SCREEN_H        equ     360
TEXT_COLS       equ     SCREEN_W/8      ; 80
TEXT_ROWS       equ     SCREEN_H/8      ; 45

; ROM-variabler, $0400–$0FFF
SV_START        equ     $0400
sv_vblcount     equ     $0400           ; L  antal vblank sedan start
sv_vblhook      equ     $0404           ; L  användarens vblank-rutin eller 0
sv_curx         equ     $0408           ; W  markörens kolumn (0–80, 80 = radslut)
sv_cury         equ     $040A           ; W  markörens rad (0–44)
sv_fg           equ     $040C           ; B  textfärg (palettindex)
sv_bg           equ     $040D           ; B  bakgrundsfärg (palettindex)
sv_screen       equ     $0410           ; L  textskärmens adress
sv_exitsp       equ     $0414           ; L  ROM:ens stack medan ett program kör, 0 = inget program
sv_progend      equ     $0418           ; L  första lediga adress efter programmets BSS
sv_path         equ     $0500           ; 256 byte: startprogrammets sökväg
SV_PATH_SIZE    equ     256
sv_header       equ     $0600           ; 28 byte: programhuvudet
SV_END          equ     $1000

; Standardfärger (palettindex)
COL_BLACK       equ     0
COL_LIGHTBLUE   equ     3
COL_RED         equ     9
COL_LIGHTGRAY   equ     14
COL_WHITE       equ     15

; ============================================================================
; ROM-huvud
; ============================================================================

        org     ROM_BASE

        dc.l    SUPER_STACK             ; $00  start-SSP
        dc.l    start                   ; $04  start-PC
        dc.b    "N68R"                  ; $08  magiskt värde
        dc.l    ROM_VERSION             ; $0C  version
        dc.l    font                    ; $10  systemtypsnittet, 256 × 8 byte
        dc.l    FREE_RAM                ; $14  första lediga RAM-adress
        dc.l    0,0                     ; $18 reserverat

; ============================================================================
; Uppstart
; ============================================================================

start:
        move.w  #$2700,sr
        lea     SUPER_STACK,sp
        moveq   #0,d0
        movec   d0,vbr

        ; Nollställ ROM-variablerna.
        lea     (SV_START).w,a0
        move.w  #(SV_END-SV_START)/4-1,d0
.clrsv: clr.l   (a0)+
        dbf     d0,.clrsv

        bsr     init_system
        bsr     boot_screen

        ; Har värden ett startprogram? Då laddas och körs det.
        move.l  #sv_path,d1
        move.l  #SV_PATH_SIZE,d2
        moveq   #HOST_BOOTPATH,d0
        bsr     host_call
        tst.l   d0
        ble.s   idle
        lea     (sv_path).w,a0
        bsr     run_program

; Tomgång: blinkande markör.
idle:
        bsr     wait_vbl
        move.l  d0,d1
        and.w   #31,d1
        bne.s   idle
        move.b  (sv_fg).w,d1
        btst    #5,d0
        beq.s   .draw
        move.b  (sv_bg).w,d1
.draw:  bsr     fill_cell
        bra.s   idle

; Vektorer, video, textskärm och avbrott som efter reset. Lämnar SR = $2000.
init_system:
        movem.l d0/a0-a1,-(sp)
        move.w  #$2700,sr

        ; Alla vektorer från 2 och uppåt går till felskärmen, utom de vi hanterar.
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

        ; Video: läge 1 med textskärmen som bitmapp.
        lea     VID,a0
        move.w  #0,VID_CTRL(a0)
        move.w  #1,VID_MODE(a0)
        move.l  #TEXT_SCREEN,VID_BITMAP(a0)
        move.l  #$000B0E1A,VID_BACKDROP(a0)
        bsr     init_palette

        move.l  #TEXT_SCREEN,(sv_screen).w
        move.b  #COL_LIGHTGRAY,(sv_fg).w
        move.b  #COL_BLACK,(sv_bg).w
        bsr     cls
        move.w  #VID_CTRL_BITMAP,VID+VID_CTRL

        ; Ingen musik och tysta röster
        clr.l   SYS+SYS_TIMER_CTRL
        clr.b   (m_playing).w
        lea     AUD,a0
        moveq   #AUD_VOICES-1,d0
.cut:   move.l  #CMD_CUT,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d0,.cut

        ; Bara vblank påslaget, inget väntande. Släpp fram avbrotten.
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

; Palett: 16 egna färger, en 6×6×6-färgkub (16–231) och 24 gråskalor (232–255).
init_palette:
        movem.l d0-d5/a0-a1,-(sp)
        lea     VID+VID_PALETTE,a0
        lea     base_palette(pc),a1
        moveq   #16-1,d0
.base:  move.l  (a1)+,(a0)+
        dbf     d0,.base

        moveq   #0,d1                   ; röd 0–5
.red:   moveq   #0,d2                   ; grön 0–5
.green: moveq   #0,d3                   ; blå 0–5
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

        moveq   #0,d1                   ; gråskala: 8, 18, …, 238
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
; Program
; ============================================================================

; Laddar och kör programmet A0 (sökväg). Programmet startar i supervisor-läge
; med SR = $2000, A0 = laddadressen, A1 = första lediga adress efter BSS och
; SP = RAM:ets slut. Det avslutas med RTS eller Exit (funktion 16), och
; ROM:en återställer då maskinen och skriver ut koden i D0.
run_program:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,a5
        bsr     load_program
        tst.l   d0
        bmi.s   run_failed
        move.l  sp,(sv_exitsp).w
        lea     PROGRAM_STACK,sp
        lea     PROGRAM_BASE,a0
        move.l  (sv_progend).w,a1
        moveq   #0,d0
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        moveq   #0,d4
        moveq   #0,d5
        moveq   #0,d6
        moveq   #0,d7
        jsr     (a0)
program_exit:                           ; D0 = slutkoden, från RTS eller Exit
        move.w  #$2700,sr
        move.l  (sv_exitsp).w,sp
        clr.l   (sv_exitsp).w
        move.l  d0,d7
        bsr     init_system
        lea     txt_exit(pc),a0
        bsr     print
        move.l  d7,d1
        bsr     print_dec
        lea     txt_exit2(pc),a0
        bsr     print
        bra.s   run_done
run_failed:
        move.l  d0,d7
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

; Laddar ett .n68-program (samma layout som TOS PRG) till PROGRAM_BASE:
; text och data läses in, BSS nollas och adresserna relokeras.
; In: A0 = sökväg. Ut: D0 = 0 eller felkod, sv_progend satt.
load_program:
        movem.l d1-d7/a0-a2,-(sp)
        move.l  a0,d1
        moveq   #0,d2                   ; läsläge
        moveq   #HOST_OPEN,d0
        bsr     host_call
        tst.l   d0
        bmi     .out
        move.l  d0,d6                   ; handtaget

        ; Huvudet: $601A, textstorlek, datastorlek, BSS-storlek, symbolstorlek,
        ; två reserverade långord och flaggan för absolut adress ($1A).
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
        cmp.l   #PROGRAM_STACK-STACK_RESERVE-PROGRAM_BASE,d5
        bhi     .close

        move.l  d6,d1                   ; text och data
        move.l  #PROGRAM_BASE,d2
        move.l  d4,d3
        moveq   #HOST_READ,d0
        bsr     host_call
        moveq   #ERR_NOT_PROGRAM,d7
        cmp.l   d4,d0
        bne     .close

        lea     PROGRAM_BASE,a0         ; nolla BSS
        add.l   d4,a0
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

        move.l  #PROGRAM_BASE+1,d0      ; första lediga adress, jämn
        add.l   d5,d0
        and.b   #$FE,d0
        move.l  d0,(sv_progend).w

        moveq   #0,d7
        tst.w   26(a2)                  ; absolut program: ingen relokering
        bne     .close

        move.l  d6,d1                   ; hoppa över symbolerna
        move.l  14(a2),d2
        moveq   #1,d3
        moveq   #HOST_SEEK,d0
        bsr     host_call
        move.l  d0,d7
        bmi     .close

        ; Resten av filen är relokeringstabellen. Läs den efter BSS.
        move.l  (sv_progend).w,a1
        move.l  d6,d1
        move.l  a1,d2
        move.l  #PROGRAM_STACK-STACK_RESERVE,d3
        sub.l   a1,d3
        moveq   #HOST_READ,d0
        bsr     host_call
        move.l  d0,d7
        bmi.s   .close
        moveq   #0,d7
        cmp.l   #4,d0
        blo.s   .close                  ; ingen tabell
        clr.b   (a1,d0.l)               ; tabellen slutar alltid med en nolla

        ; Första långordet: offset till första adressen, 0 = inga.
        ; Sedan en byte per adress: avståndet till nästa, 1 = gå 254 byte, 0 = slut.
        move.l  (a1)+,d0
        beq.s   .close
        moveq   #ERR_NOT_PROGRAM,d7
        cmp.l   d4,d0
        bhs.s   .close
        lea     PROGRAM_BASE,a0
        move.l  a0,d1                   ; laddadressen läggs till
        lea     -4(a0,d4.l),a2          ; sista tillåtna adressen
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
        moveq   #0,d7

.close: move.l  d6,d1
        moveq   #HOST_CLOSE,d0
        bsr     host_call
        move.l  d7,d0
.out:   movem.l (sp)+,d1-d7/a0-a2
        rts

; Ut: A0 = text för felkoden D0.
error_text:
        move.l  d1,-(sp)
        lea     err_table(pc),a0
.find:  move.w  (a0)+,d1                ; felkod, 0 = tabellens slut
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

; D0 = kommando, D1–D3 = argument. Ut: D0 = svar.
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
; Avbrott och undantag
; ============================================================================

vblank:
        move.l  #1<<IRQ_VBLANK,SYS+SYS_IRQ_PENDING ; kvittera
        addq.l  #1,(sv_vblcount).w
        tst.l   (sv_vblhook).w
        beq.s   .done
        movem.l d0-d7/a0-a6,-(sp)
        move.l  (sv_vblhook).w,a0
        jsr     (a0)
        movem.l (sp)+,d0-d7/a0-a6
.done:  rte

; Ohanterat undantag: visa vektor och PC, och stanna maskinen.
; 68040-ramen börjar alltid med SR (word), PC (long), format/vektor (word).
exception:
        move.w  #$2700,sr
        move.w  6(sp),d7
        and.w   #$0FFF,d7
        lsr.w   #2,d7                   ; vektornummer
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
; TRAP #1 – ROM-API. D0 = funktionsnummer, svar i D0. Övriga register bevaras.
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
        dc.w    f_put_char-functab      ; 1  PutChar      D1 = Unicode-tecken
        dc.w    f_print-functab         ; 2  Print        A0 = UTF-8-sträng, nollavslutad
        dc.w    f_locate-functab        ; 3  Locate       D1 = kolumn, D2 = rad
        dc.w    f_cls-functab           ; 4  Cls
        dc.w    f_set_color-functab     ; 5  SetColor     D1 = text, D2 = bakgrund
        dc.w    f_wait_vbl-functab      ; 6  WaitVbl      → D0 = vblank-räknaren
        dc.w    f_print_hex-functab     ; 7  PrintHex     D1 = värde, D2 = antal siffror 1–8
        dc.w    f_print_dec-functab     ; 8  PrintDec     D1 = värde med tecken
        dc.w    f_get_cursor-functab    ; 9  GetCursor    → D0 = kolumn << 16 | rad
        dc.w    f_set_vbl_hook-functab  ; 10 SetVblHook   A0 = rutin eller 0
        dc.w    f_open-functab          ; 11 Open         A0 = sökväg, D1 = läge → handtag
        dc.w    f_close-functab         ; 12 Close        D1 = handtag
        dc.w    f_read-functab          ; 13 Read         D1 = handtag, A0 = buffert, D2 = längd → antal
        dc.w    f_write-functab         ; 14 Write        D1 = handtag, A0 = buffert, D2 = längd → antal
        dc.w    f_seek-functab          ; 15 Seek         D1 = handtag, D2 = position, D3 = varifrån → position
        dc.w    f_exit-functab          ; 16 Exit         D1 = slutkod
        dc.w    f_load-functab          ; 17 Load         A0 = sökväg, A1 = buffert, D1 = max → antal
        dc.w    f_music_play-functab    ; 18 MusicPlay    A0 = låt, D1 = loop
        dc.w    f_music_stop-functab    ; 19 MusicStop
        dc.w    f_music_pos-functab     ; 20 MusicPos     → plats << 16 | rad, −1 = spelar inte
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
        moveq   #0,d2                   ; läsläge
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

; ============================================================================
; Textskärmen. Alla rutiner bevarar register utom där svaret står.
; ============================================================================

; Väntar på nästa vblank. Ut: D0 = vblank-räknaren.
wait_vbl:
        move.l  (sv_vblcount).w,d0
.wait:  stop    #$2000
        cmp.l   (sv_vblcount).w,d0
        beq.s   .wait
        move.l  (sv_vblcount).w,d0
        rts

; D1 = textfärg, D2 = bakgrundsfärg.
set_color:
        move.b  d1,(sv_fg).w
        move.b  d2,(sv_bg).w
        rts

; D1 = kolumn, D2 = rad. Värden utanför skärmen kläms till kanten.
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

; Rensar skärmen med bakgrundsfärgen och flyttar markören hem.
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
        clr.l   (sv_curx).w             ; kolumn och rad
        movem.l (sp)+,d0-d1/a0
        rts

; Ut: D0 = bakgrundsfärgen i alla fyra byte.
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

; Skriver ut en nollavslutad UTF-8-sträng. A0 = strängen.
; Tecken utanför Latin-1 och felaktiga sekvenser blir '?'.
print:
        movem.l d0-d2/a0,-(sp)
.next:  moveq   #0,d1
        move.b  (a0)+,d1
        beq.s   .done
        bpl.s   .put                    ; ASCII
        move.b  d1,d0
        and.b   #$E0,d0
        cmp.b   #$C0,d0
        bne.s   .bad                    ; 3–4-byteföljd eller lös fortsättningsbyte
        move.b  (a0),d0                 ; tvåbyteföljd: U+0080–U+07FF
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
.skip:  move.b  (a0),d0                 ; hoppa över fortsättningsbyte
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .put
        addq.l  #1,a0
        bra.s   .skip
.put:   bsr     put_char
        bra.s   .next
.done:  movem.l (sp)+,d0-d2/a0
        rts

; Skriver ut ett tecken. D1.L = Unicode-kodpunkt.
; Styrtecken: 8 backsteg, 9 tab, 10 ny rad, 12 rensa skärmen, 13 radstart.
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
        bra.s   .done                   ; andra styrtecken ignoreras
.glyph: cmp.l   #255,d1
        bls.s   .latin1
        moveq   #'?',d1
.latin1:
        cmp.w   #TEXT_COLS,(sv_curx).w
        blo.s   .draw
        bsr     newline                 ; fördröjd radbrytning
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

; Markören till början av nästa rad. Rullar skärmen vid sista raden.
newline:
        clr.w   (sv_curx).w
        addq.w  #1,(sv_cury).w
        cmp.w   #TEXT_ROWS,(sv_cury).w
        blo.s   .done
        bsr     scroll
        move.w  #TEXT_ROWS-1,(sv_cury).w
.done:  rts

; Flyttar hela textskärmen upp en rad och rensar den nedersta.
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

; Ut: A0 = adressen till markörens tecken­ruta. Kolumn 80 räknas som 79.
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

; Ritar tecknet D1 (0–255) vid markören med aktuella färger.
draw_glyph:
        movem.l d0-d5/a0-a1,-(sp)
        bsr     cell_address
        lea     font(pc),a1
        and.w   #$FF,d1
        lsl.w   #3,d1
        add.w   d1,a1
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

; Fyller markörens teckenruta med färgen D1.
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

; Skriver D1 som hex med D2 siffror (1–8, kläms).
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

; Skriver D1 som ett decimaltal med tecken.
print_dec:
        movem.l d0-d3,-(sp)
        move.l  d1,d0
        bpl.s   .pos
        moveq   #'-',d1
        bsr     put_char
        neg.l   d0                      ; $80000000 blir rätt som teckenlöst tal
.pos:   moveq   #0,d3
.div:   divul.l #10,d2:d0               ; d0 = d0/10, d2 = rest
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
        dc.l    $FF0B0E1A               ; 0  svart (nästan, blåton)
        dc.l    $FF1D2B53               ; 1  mörkblå
        dc.l    $FF2E5FD0               ; 2  blå
        dc.l    $FF5FA8FF               ; 3  ljusblå
        dc.l    $FF2EC4C4               ; 4  cyan
        dc.l    $FF1E7A3C               ; 5  mörkgrön
        dc.l    $FF4CC85A               ; 6  grön
        dc.l    $FFF2D64B               ; 7  gul
        dc.l    $FFF08A2E               ; 8  orange
        dc.l    $FFE0453A               ; 9  röd
        dc.l    $FFF27BB0               ; 10 rosa
        dc.l    $FF8A4FD8               ; 11 lila
        dc.l    $FF7A5233               ; 12 brun
        dc.l    $FF5A6170               ; 13 grå
        dc.l    $FFA9B1C0               ; 14 ljusgrå
        dc.l    $FFF4F6FA               ; 15 vit

hex_digits:
        dc.b    "0123456789ABCDEF"

exc_names:
        dc.w    .n2-exc_names, .n3-exc_names, .n4-exc_names, .n5-exc_names
        dc.w    .n6-exc_names, .n7-exc_names, .n8-exc_names, .n9-exc_names
        dc.w    .n10-exc_names, .n11-exc_names
.n2:    dc.b    "bussfel",0
.n3:    dc.b    "adressfel",0
.n4:    dc.b    "otillåten instruktion",0
.n5:    dc.b    "division med noll",0
.n6:    dc.b    "CHK",0
.n7:    dc.b    "TRAPV",0
.n8:    dc.b    "privilegiebrott",0
.n9:    dc.b    "trace",0
.n10:   dc.b    "line A",0
.n11:   dc.b    "line F",0

txt_title:      dc.b    "N O V A   6 8",0
txt_machine:    dc.b    "68040 · 100 MHz · 128 MB RAM",0
txt_rom:        dc.b    "System-ROM 0.1",0
txt_ready:      dc.b    "Klar.",0
txt_exc1:       dc.b    "*** Undantag ",0
txt_paren:      dc.b    " (",0
txt_exc2:       dc.b    " vid $",0
txt_exc3:       dc.b    " ***",0
txt_exit:       dc.b    "Programmet avslutades med kod ",0
txt_exit2:      dc.b    ".",10,0
txt_load1:      dc.b    "Kunde inte starta ",0
txt_load2:      dc.b    ": ",0

err_table:
        dc.w    ERR_NOT_FOUND,.e1-err_table
        dc.w    ERR_ACCESS,.e3-err_table
        dc.w    ERR_IO,.e5-err_table
        dc.w    ERR_NO_DRIVE,.e7-err_table
        dc.w    ERR_NOT_PROGRAM,.e20-err_table
        dc.w    ERR_TOO_BIG,.e21-err_table
        dc.w    ERR_NOT_SONG,.e22-err_table
        dc.w    0
.e1:    dc.b    "filen finns inte",0
.e3:    dc.b    "åtkomst nekad",0
.e5:    dc.b    "läsfel",0
.e7:    dc.b    "ingen enhet monterad",0
.e20:   dc.b    "inte ett Nova 68-program",0
.e21:   dc.b    "programmet ryms inte i RAM",0
.e22:   dc.b    "inte en Nova 68-låt",0
txt_err_unknown:
        dc.b    "okänt fel",0
        even

        even
        include "music.s"

; Systemtypsnittet: 256 tecken (Latin-1) × 8 byte, bit 7 = vänstra pixeln.
font:
        include "font8x8.s"
