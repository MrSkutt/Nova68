; Plays a song from the tracker in AMOS Like Basic with the ROM's player.
;
; The song was converted with:
;   dotnet run --project ../../../../src/Nova68.Convert -- acid_sunrise.amostrk
;
; Build:  rmac -p -m68040 -i../../../../sdk -o music.n68 music.s
; Run:    dotnet run --project ../../../../src/Nova68.Host -- music.n68

        include "nova68.i"

        text

start:
        move.l  a1,a5                   ; the song is read into free RAM after the program

        rom     ROM_CLS
        moveq   #3,d1
        moveq   #0,d2
        rom     ROM_SETCOLOR
        lea     heading,a0
        rom     ROM_PRINT

        ; Read the song
        lea     songfile,a0
        move.l  a5,a1
        move.l  #4*1024*1024,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi     error

        ; The title is in the song: its offset is at $28
        moveq   #15,d1
        moveq   #0,d2
        rom     ROM_SETCOLOR
        lea     txt_title,a0
        rom     ROM_PRINT
        move.l  a5,a0
        add.l   $28(a5),a0
        rom     ROM_PRINT
        lea     txt_channels,a0
        rom     ROM_PRINT
        moveq   #0,d1
        move.w  6(a5),d1
        rom     ROM_PRINTDEC
        lea     txt_kanaler,a0
        rom     ROM_PRINT

        ; Play, and start again when it ends
        move.l  a5,a0
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        tst.l   d0
        bmi.s   error

        moveq   #14,d1
        moveq   #0,d2
        rom     ROM_SETCOLOR
loop:   rom     ROM_WAITVBL
        moveq   #2,d1
        moveq   #7,d2
        rom     ROM_LOCATE
        rom     ROM_MUSICPOS
        move.l  d0,d6
        lea     txt_position,a0
        rom     ROM_PRINT
        move.l  d6,d1
        swap    d1
        moveq   #2,d2
        rom     ROM_PRINTHEX
        lea     txt_row,a0
        rom     ROM_PRINT
        move.l  d6,d1
        moveq   #2,d2
        rom     ROM_PRINTHEX
        bra.s   loop

error:  move.l  d0,d6
        moveq   #9,d1
        moveq   #0,d2
        rom     ROM_SETCOLOR
        lea     txt_error,a0
        rom     ROM_PRINT
        move.l  d6,d1
        rom     ROM_PRINTDEC
        move.l  d6,d0
        rts

        data

songfile:       dc.b    "acid_sunrise.n68s",0
heading:        dc.b    10,"  Nova 68 plays a song from AMOS Like Basic",10,10,0
txt_title:      dc.b    "  Title:    ",0
txt_channels:   dc.b    10,"  Channels: ",0
txt_kanaler:    dc.b    10,0
txt_position:   dc.b    "Position ",0
txt_row:        dc.b    "  row ",0
txt_error:      dc.b    10,"  Could not play the song, error ",0
