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
P_TILED0        equ     206584
P_TILED1        equ     219472
P_RAFT          equ     232280
P_BARREL        equ     242784
P_TABLE         equ     254872
P_POT           equ     285608
P_WALLR0        equ     292576
P_WALLR1        equ     322912
P_WALLR2        equ     353584
P_WALLR3        equ     384008
P_WALLR4        equ     414200
P_WALLR5        equ     444736
P_DOORR         equ     475080
P_ARCHR         equ     504432
P_WALLL0        equ     532624
P_WALLL1        equ     561896
P_WALLL2        equ     591704
P_WALLL3        equ     621720
P_WALLL4        equ     651832
P_WALLL5        equ     681648
P_DOORL         equ     711584
P_ARCHL         equ     740824
P_GATER         equ     769016
P_SIGNR         equ     780960
P_STAIRR        equ     783032
P_GATEL         equ     799184
P_SIGNL         equ     811128
P_STAIRL        equ     813200
P_BIG_W         equ     829352
P_BIG_I         equ     864304
P_BIG_C         equ     884408
P_BIG_K         equ     911256
P_POOL          equ     1454288
; Which cubes a letter fills: a byte a layer, along x from the highest bit
cubes_W:    dc.b    $6C,$6C,$7C,$7C,$5E,$D6,$C6,$C6
cubes_I:    dc.b    $38,$38,$10,$10,$10,$10,$10,$3C
cubes_C:    dc.b    $38,$7C,$44,$C0,$C0,$44,$7E,$3C
cubes_K:    dc.b    $46,$4E,$4C,$78,$70,$58,$4C,$46
wick_poses:
        dc.l    942608
        dc.l    948448
        dc.l    954032
        dc.l    959800
        dc.l    965712
        dc.l    971544
        dc.l    977168
        dc.l    983048
        dc.l    989088
        dc.l    994896
        dc.l    1000736
        dc.l    1006832
        dc.l    1012728
        dc.l    1018384
        dc.l    1024168
        dc.l    1029912
        dc.l    1035648
        dc.l    1041304
        dc.l    1047088
        dc.l    1052824
        dc.l    1058560
        dc.l    1064632
        dc.l    1070896
        dc.l    1076440
        dc.l    1081880
        dc.l    1087576
        dc.l    1093408
        dc.l    1099032
        dc.l    1104432
        dc.l    1109944
        dc.l    1115624
        dc.l    1121200
        dc.l    1127048
        dc.l    1132872
        dc.l    1138288
        dc.l    1143784
        dc.l    1149552
        dc.l    1155600
        dc.l    1161376
        dc.l    1166736
        dc.l    1172464
        dc.l    1178384
        dc.l    1184048
        dc.l    1189816
        dc.l    1195320
        dc.l    1201216
        dc.l    1207136
        dc.l    1213200
        dc.l    1219440
        dc.l    1225448
        dc.l    1231384
        dc.l    1237480
        dc.l    1243824
        dc.l    1249904
        dc.l    1255832
        dc.l    1262040
        dc.l    1267784
        dc.l    1273608
        dc.l    1279536
        dc.l    1285528
        dc.l    1291488
        dc.l    1297320
        dc.l    1303168
        dc.l    1309072
        dc.l    1314952
        dc.l    1321216
        dc.l    1327528
        dc.l    1332960
        dc.l    1338528
        dc.l    1344272
        dc.l    1350256
        dc.l    1355984
        dc.l    1361536
        dc.l    1367240
        dc.l    1373096
        dc.l    1378744
        dc.l    1384600
        dc.l    1390384
        dc.l    1396000
        dc.l    1401488
        dc.l    1407392
        dc.l    1413496
        dc.l    1419336
        dc.l    1424960
        dc.l    1430832
        dc.l    1436976
        dc.l    1442856
        dc.l    1448584
flames:
        dc.l    1564048
        dc.l    1565128
        dc.l    1566304
        dc.l    1567432
        dc.l    1568608
        dc.l    1569632
        dc.l    1570568
        dc.l    1571536
        dc.l    1572456
        dc.l    1573704
        dc.l    1575088
        dc.l    1576416
        dc.l    1577768
        dc.l    1578984
        dc.l    1580088
        dc.l    1581256
        dc.l    1582360
        dc.l    1583408
        dc.l    1584544
        dc.l    1585632
        dc.l    1586792
        dc.l    1587824
        dc.l    1588760
        dc.l    1589752
        dc.l    1590680
        dc.l    1591272
        dc.l    1591936
        dc.l    1592568
        dc.l    1593240
        dc.l    1593880
        dc.l    1594440
        dc.l    1595032
        dc.l    1595584
        dc.l    1596272
        dc.l    1597048
        dc.l    1597784
        dc.l    1598552
        dc.l    1599264
        dc.l    1599912
        dc.l    1600584
        dc.l    1601240
        dc.l    1601872
        dc.l    1602528
        dc.l    1603192
        dc.l    1603880
        dc.l    1604472
        dc.l    1605024
        dc.l    1605608
        dc.l    1606176
        dc.l    1606504
        dc.l    1606848
        dc.l    1607192
        dc.l    1607560
        dc.l    1607888
        dc.l    1608192
        dc.l    1608512
        dc.l    1608808
        dc.l    1609184
        dc.l    1609608
        dc.l    1610016
        dc.l    1610424
        dc.l    1610800
        dc.l    1611136
        dc.l    1611488
        dc.l    1611824
        dc.l    1612144
        dc.l    1612496
        dc.l    1612816
        dc.l    1613152
        dc.l    1613464
        dc.l    1613752
        dc.l    1614048
fires_pieces:
        dc.l    1614320
        dc.l    1619128
        dc.l    1624448
        dc.l    1629528
        dc.l    1634808
        dc.l    1639608
        dc.l    1643880
        dc.l    1648328
drop:
        dc.l    1457872
rings:
        dc.l    1458256
        dc.l    1458960
        dc.l    1460032
        dc.l    1461600
        dc.l    1463792
        dc.l    1466752
panes:
        dc.l    1470528
        dc.l    1475736
shades:
        dc.l    1480944
        dc.l    1486136
        dc.l    1491328
        dc.l    1496520
        dc.l    1501712
        dc.l    1506920
        dc.l    1512128
        dc.l    1517336
        dc.l    1522544
        dc.l    1527752
        dc.l    1532960
        dc.l    1538168
        dc.l    1543376
        dc.l    1548544
        dc.l    1553712
        dc.l    1558880
