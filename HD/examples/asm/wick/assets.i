; Made by make_graphics.cs
NORMALS         equ     32
WICK_POSES      equ     11
P_FLOOR0        equ     0
P_FLOOR1        equ     12112
P_FLOOR2        equ     24240
P_FLOOR3        equ     36352
P_BLOCK0        equ     48728
P_BLOCK1        equ     76336
P_BLOCK2        equ     97640
P_SLAB          equ     125248
P_CUBE          equ     142808
P_PILLAR        equ     150000
P_CRATE         equ     176504
P_BRAZIER       equ     198984
P_WALLR0        equ     206584
P_WALLR1        equ     236920
P_WALLR2        equ     267592
P_WALLR3        equ     298016
P_WALLR4        equ     328200
P_DOORR         equ     358736
P_ARCHR         equ     387008
P_WALLL0        equ     415200
P_WALLL1        equ     444472
P_WALLL2        equ     474280
P_WALLL3        equ     504296
P_WALLL4        equ     534408
P_DOORL         equ     564224
P_ARCHL         equ     592384
P_BIG_W         equ     620576
P_BIG_I         equ     655528
P_BIG_C         equ     675632
P_BIG_K         equ     702480
; Which cubes a letter fills: a byte a layer, along x from the highest bit
cubes_W:    dc.b    $6C,$6C,$7C,$7C,$5E,$D6,$C6,$C6
cubes_I:    dc.b    $38,$38,$10,$10,$10,$10,$10,$3C
cubes_C:    dc.b    $38,$7C,$44,$C0,$C0,$44,$7E,$3C
cubes_K:    dc.b    $46,$4E,$4C,$78,$70,$58,$4C,$46
wick_poses:
        dc.l    733832
        dc.l    739672
        dc.l    745256
        dc.l    751024
        dc.l    756936
        dc.l    762768
        dc.l    768392
        dc.l    774272
        dc.l    780312
        dc.l    786120
        dc.l    791960
        dc.l    798056
        dc.l    803952
        dc.l    809608
        dc.l    815392
        dc.l    821136
        dc.l    826872
        dc.l    832528
        dc.l    838312
        dc.l    844048
        dc.l    849784
        dc.l    855856
        dc.l    862120
        dc.l    867664
        dc.l    873104
        dc.l    878800
        dc.l    884632
        dc.l    890256
        dc.l    895656
        dc.l    901168
        dc.l    906848
        dc.l    912424
        dc.l    918272
        dc.l    924096
        dc.l    929512
        dc.l    935008
        dc.l    940776
        dc.l    946824
        dc.l    952600
        dc.l    957960
        dc.l    963688
        dc.l    969608
        dc.l    975272
        dc.l    981040
        dc.l    986544
        dc.l    992440
        dc.l    998360
        dc.l    1004424
        dc.l    1010664
        dc.l    1016672
        dc.l    1022608
        dc.l    1028704
        dc.l    1035048
        dc.l    1041128
        dc.l    1047056
        dc.l    1053264
        dc.l    1059008
        dc.l    1064832
        dc.l    1070760
        dc.l    1076752
        dc.l    1082712
        dc.l    1088544
        dc.l    1094392
        dc.l    1100296
        dc.l    1106176
        dc.l    1112440
        dc.l    1118752
        dc.l    1124184
        dc.l    1129752
        dc.l    1135496
        dc.l    1141480
        dc.l    1147208
        dc.l    1152760
        dc.l    1158464
        dc.l    1164320
        dc.l    1169968
        dc.l    1175824
        dc.l    1181608
        dc.l    1187224
        dc.l    1192712
        dc.l    1198616
        dc.l    1204720
        dc.l    1210560
        dc.l    1216184
        dc.l    1222056
        dc.l    1228200
        dc.l    1234080
        dc.l    1239808
flames:
        dc.l    1245512
        dc.l    1246760
        dc.l    1248144
        dc.l    1249472
        dc.l    1250824
        dc.l    1252040
        dc.l    1253144
        dc.l    1254312
fires_pieces:
        dc.l    1255416
        dc.l    1260224
        dc.l    1265544
        dc.l    1270624
        dc.l    1275904
        dc.l    1280704
        dc.l    1284976
        dc.l    1289424
