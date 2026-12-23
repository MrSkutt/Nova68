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
P_WALLR4        equ     328208
P_DOORR         equ     358744
P_ARCHR         equ     388096
P_WALLL0        equ     416288
P_WALLL1        equ     445560
P_WALLL2        equ     475368
P_WALLL3        equ     505384
P_WALLL4        equ     535496
P_DOORL         equ     565312
P_ARCHL         equ     594552
P_GATER         equ     622744
P_SIGNR         equ     634688
P_STAIRR        equ     636760
P_GATEL         equ     652912
P_SIGNL         equ     664856
P_STAIRL        equ     666928
P_BIG_W         equ     683080
P_BIG_I         equ     718032
P_BIG_C         equ     738136
P_BIG_K         equ     764984
P_POOL          equ     1308016
; Which cubes a letter fills: a byte a layer, along x from the highest bit
cubes_W:    dc.b    $6C,$6C,$7C,$7C,$5E,$D6,$C6,$C6
cubes_I:    dc.b    $38,$38,$10,$10,$10,$10,$10,$3C
cubes_C:    dc.b    $38,$7C,$44,$C0,$C0,$44,$7E,$3C
cubes_K:    dc.b    $46,$4E,$4C,$78,$70,$58,$4C,$46
wick_poses:
        dc.l    796336
        dc.l    802176
        dc.l    807760
        dc.l    813528
        dc.l    819440
        dc.l    825272
        dc.l    830896
        dc.l    836776
        dc.l    842816
        dc.l    848624
        dc.l    854464
        dc.l    860560
        dc.l    866456
        dc.l    872112
        dc.l    877896
        dc.l    883640
        dc.l    889376
        dc.l    895032
        dc.l    900816
        dc.l    906552
        dc.l    912288
        dc.l    918360
        dc.l    924624
        dc.l    930168
        dc.l    935608
        dc.l    941304
        dc.l    947136
        dc.l    952760
        dc.l    958160
        dc.l    963672
        dc.l    969352
        dc.l    974928
        dc.l    980776
        dc.l    986600
        dc.l    992016
        dc.l    997512
        dc.l    1003280
        dc.l    1009328
        dc.l    1015104
        dc.l    1020464
        dc.l    1026192
        dc.l    1032112
        dc.l    1037776
        dc.l    1043544
        dc.l    1049048
        dc.l    1054944
        dc.l    1060864
        dc.l    1066928
        dc.l    1073168
        dc.l    1079176
        dc.l    1085112
        dc.l    1091208
        dc.l    1097552
        dc.l    1103632
        dc.l    1109560
        dc.l    1115768
        dc.l    1121512
        dc.l    1127336
        dc.l    1133264
        dc.l    1139256
        dc.l    1145216
        dc.l    1151048
        dc.l    1156896
        dc.l    1162800
        dc.l    1168680
        dc.l    1174944
        dc.l    1181256
        dc.l    1186688
        dc.l    1192256
        dc.l    1198000
        dc.l    1203984
        dc.l    1209712
        dc.l    1215264
        dc.l    1220968
        dc.l    1226824
        dc.l    1232472
        dc.l    1238328
        dc.l    1244112
        dc.l    1249728
        dc.l    1255216
        dc.l    1261120
        dc.l    1267224
        dc.l    1273064
        dc.l    1278688
        dc.l    1284560
        dc.l    1290704
        dc.l    1296584
        dc.l    1302312
flames:
        dc.l    1417776
        dc.l    1418856
        dc.l    1420032
        dc.l    1421160
        dc.l    1422336
        dc.l    1423360
        dc.l    1424296
        dc.l    1425264
        dc.l    1426184
        dc.l    1427432
        dc.l    1428816
        dc.l    1430144
        dc.l    1431496
        dc.l    1432712
        dc.l    1433816
        dc.l    1434984
        dc.l    1436088
        dc.l    1437136
        dc.l    1438272
        dc.l    1439360
        dc.l    1440520
        dc.l    1441552
        dc.l    1442488
        dc.l    1443480
        dc.l    1444408
        dc.l    1445000
        dc.l    1445664
        dc.l    1446296
        dc.l    1446968
        dc.l    1447608
        dc.l    1448168
        dc.l    1448760
        dc.l    1449312
        dc.l    1450000
        dc.l    1450776
        dc.l    1451512
        dc.l    1452280
        dc.l    1452992
        dc.l    1453640
        dc.l    1454312
        dc.l    1454968
        dc.l    1455600
        dc.l    1456256
        dc.l    1456920
        dc.l    1457608
        dc.l    1458200
        dc.l    1458752
        dc.l    1459336
        dc.l    1459904
        dc.l    1460232
        dc.l    1460576
        dc.l    1460920
        dc.l    1461288
        dc.l    1461616
        dc.l    1461920
        dc.l    1462240
        dc.l    1462536
        dc.l    1462912
        dc.l    1463336
        dc.l    1463744
        dc.l    1464152
        dc.l    1464528
        dc.l    1464864
        dc.l    1465216
        dc.l    1465552
        dc.l    1465872
        dc.l    1466224
        dc.l    1466544
        dc.l    1466880
        dc.l    1467192
        dc.l    1467480
        dc.l    1467776
fires_pieces:
        dc.l    1468048
        dc.l    1472856
        dc.l    1478176
        dc.l    1483256
        dc.l    1488536
        dc.l    1493336
        dc.l    1497608
        dc.l    1502056
drop:
        dc.l    1311600
rings:
        dc.l    1311984
        dc.l    1312688
        dc.l    1313760
        dc.l    1315328
        dc.l    1317520
        dc.l    1320480
panes:
        dc.l    1324256
        dc.l    1329464
shades:
        dc.l    1334672
        dc.l    1339864
        dc.l    1345056
        dc.l    1350248
        dc.l    1355440
        dc.l    1360648
        dc.l    1365856
        dc.l    1371064
        dc.l    1376272
        dc.l    1381480
        dc.l    1386688
        dc.l    1391896
        dc.l    1397104
        dc.l    1402272
        dc.l    1407440
        dc.l    1412608
