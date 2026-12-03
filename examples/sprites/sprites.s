; Tile-lager och sprites: två lager som scrollar olika fort (parallax), 16 roterande
; och pulserande guldstjärnor med halvgenomskinligt sken, och Acid Sunrise i bakgrunden.
;
; Grafiken görs av make_assets.cs:  dotnet run make_assets.cs
; Bygg:  rmac -p -m68040 -i../../sdk -o sprites.n68 sprites.s
; Kör:   dotnet run --project ../../src/Nova68.Host -- sprites.n68

        include "nova68.i"

GEMS            equ     16
SKY             equ     $0C0A24         ; bakgrundsfärgen, natthimmel

        text

start:
        move.l  a1,a5                   ; ledigt RAM efter programmet, till låten

        ; Musiken, om låten finns
        lea     songfile,a0
        move.l  a5,a1
        move.l  #1024*1024,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi.s   .nomusic
        move.l  a5,a0
        moveq   #1,d1
        rom     ROM_MUSICPLAY
.nomusic:

        lea     VID,a6
        move.w  #1,VID_MODE(a6)         ; 640 × 360
        clr.w   VID_CTRL(a6)            ; inget bitmapplager: textskärmen göms
        move.l  #SKY,VID_BACKDROP(a6)

        ; Egna färger på 64–127
        lea     VID_PALETTE+(64*4)(a6),a0
        lea     palette,a1
        moveq   #64-1,d0
.pal:   move.l  (a1)+,(a0)+
        dbf     d0,.pal

        ; Tile-lager 1: berg långt bort. Kartan är 23 tiles = 368 pixlar hög,
        ; så den scrollas ner 8 pixlar för att bergen ska stå på skärmens nederkant.
        lea     VID_TILE+VID_TILE_SIZE(a6),a0
        move.w  #64,TL_MAPW(a0)
        move.w  #23,TL_MAPH(a0)
        move.l  #far_map,TL_MAP(a0)
        move.l  #far_tiles,TL_TILES(a0)
        move.l  #8,TL_SCROLLY(a0)
        move.w  #TL_ON|TL_16,TL_CTRL(a0)

        ; Tile-lager 0: kullarna framför
        lea     VID_TILE(a6),a0
        move.w  #64,TL_MAPW(a0)
        move.w  #23,TL_MAPH(a0)
        move.l  #near_map,TL_MAP(a0)
        move.l  #near_tiles,TL_TILES(a0)
        move.l  #8,TL_SCROLLY(a0)
        move.w  #TL_ON|TL_16,TL_CTRL(a0)

        ; Sprites i par: skenet (2n) och stjärnan framför det (2n + 1).
        ; Prioritet 2: framför bergen men bakom kullarna.
        lea     VID_SPRITE(a6),a0
        moveq   #GEMS-1,d0
.sprite:
        move.l  #glow,SPR_IMAGE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #64,SPR_H(a0)
        move.w  #SPR_ON|(2<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        move.l  #gem,SPR_IMAGE(a0)
        move.w  #32,SPR_W(a0)
        move.w  #32,SPR_H(a0)
        move.w  #SPR_ON|(2<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.sprite

loop:   rom     ROM_WAITVBL
        move.l  d0,d7                   ; bildrutan

        ; Parallax: bergen en halv pixel per bildruta, kullarna två
        move.l  d7,d0
        lsr.l   #1,d0
        move.l  d0,VID_TILE+VID_TILE_SIZE+TL_SCROLLX(a6)
        move.l  d7,d0
        add.l   d0,d0
        move.l  d0,VID_TILE+TL_SCROLLX(a6)

        lea     VID_SPRITE(a6),a0
        lea     sine,a1
        moveq   #0,d6                   ; stjärna i
.gem:
        ; x = 304 + sin(2t + 16i) · 280
        move.w  d7,d0
        add.w   d0,d0
        move.w  d6,d1
        lsl.w   #4,d1
        add.w   d1,d0
        bsr     sin
        muls.w  #280,d0
        moveq   #15,d1
        asr.l   d1,d0
        add.w   #304,d0
        move.w  d0,d4                   ; x

        ; y = 150 + cos(3t + 40i) · 90
        move.w  d7,d0
        mulu.w  #3,d0
        move.w  d6,d1
        mulu.w  #40,d1
        add.w   d1,d0
        add.w   #64,d0                  ; cos = sin en kvarts varv senare
        bsr     sin
        muls.w  #90,d0
        moveq   #15,d1
        asr.l   d1,d0
        add.w   #150,d0
        move.w  d0,d5                   ; y

        ; Skenet: 64 × 64 runt stjärnans mitt
        move.w  d4,d0
        sub.w   #16,d0
        bsr     fixed
        move.l  d0,SPR_X(a0)
        move.w  d5,d0
        sub.w   #16,d0
        bsr     fixed
        move.l  d0,SPR_Y(a0)
        ; Skenet pulserar: skala 0,75 – 1,25
        move.w  d7,d0
        lsl.w   #2,d0
        move.w  d6,d1
        lsl.w   #4,d1
        add.w   d1,d0
        bsr     sin
        asr.w   #1,d0
        ext.l   d0
        add.l   #$10000,d0
        move.l  d0,SPR_SCALEX(a0)
        move.l  d0,SPR_SCALEY(a0)
        lea     VID_SPRITE_SIZE(a0),a0

        ; Stjärnan: vrids, och åt andra hållet varannan
        move.w  d4,d0
        bsr     fixed
        move.l  d0,SPR_X(a0)
        move.w  d5,d0
        bsr     fixed
        move.l  d0,SPR_Y(a0)
        move.w  d7,d0
        mulu.w  #350,d0
        move.w  d6,d1
        moveq   #12,d2
        lsl.w   d2,d1
        add.w   d1,d0
        btst    #0,d6
        beq.s   .turn
        neg.w   d0
.turn:  move.w  d0,SPR_ANGLE(a0)
        lea     VID_SPRITE_SIZE(a0),a0

        addq.w  #1,d6
        cmp.w   #GEMS,d6
        blo     .gem
        bra     loop

; D0.W = vinkel, 256 per varv. Ut: D0.W = sinus · 32767.
sin:    and.w   #255,d0
        add.w   d0,d0
        move.w  (a1,d0.w),d0
        rts

; D0.W = pixlar. Ut: D0.L = samma som 16.16.
fixed:  ext.l   d0
        swap    d0
        clr.w   d0
        rts

        data

songfile:
        dc.b    "acid_sunrise.n68s",0
        even

        include "assets.s"
