; Grafik till sprites-demot. Genererad av make_assets.cs, ändra inte för hand.

; Palett 64–127, $AARRGGBB
palette:
        incbin  "assets/palette.bin"
        even

; far: karta 64 × 23, ett word per tile
far_map:
        incbin  "assets/far_map.bin"
        even

; far: 725 tiles à 16 × 16
far_tiles:
        incbin  "assets/far_tiles.bin"
        even

; near: karta 64 × 23, ett word per tile
near_map:
        incbin  "assets/near_map.bin"
        even

; near: 194 tiles à 16 × 16
near_tiles:
        incbin  "assets/near_tiles.bin"
        even

; Guldstjärna 32 × 32
gem:
        incbin  "assets/gem.bin"
        even

; Sken 64 × 64
glow:
        incbin  "assets/glow.bin"
        even

; Sinus: 256 steg per varv, ±32767
sine:
        incbin  "assets/sine.bin"
        even
