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
P_CRENELX       equ     292576
P_CRENELY       equ     302016
P_PYRE          equ     311456
P_HATCH         equ     328000
P_CASE          equ     334328
P_CASELOW       equ     384472
P_BOOKS         equ     413800
P_DESK          equ     419888
P_GLOBE         equ     453680
P_RUG           equ     459920
P_TRUNK         equ     484944
P_BOARDS0       equ     500552
P_BOARDS1       equ     512264
P_LOOSE         equ     523984
P_ROPE          equ     533288
P_BEAM          equ     556512
P_WALLR0        equ     588736
P_WALLR1        equ     619072
P_WALLR2        equ     649744
P_WALLR3        equ     680168
P_WALLR4        equ     710360
P_WALLR5        equ     740896
P_WALLR6        equ     771240
P_WALLR7        equ     799776
P_DOORR         equ     827968
P_ARCHR         equ     857320
P_WALLL0        equ     885512
P_WALLL1        equ     914784
P_WALLL2        equ     944592
P_WALLL3        equ     974608
P_WALLL4        equ     1004720
P_WALLL5        equ     1034536
P_WALLL6        equ     1064472
P_WALLL7        equ     1093008
P_DOORL         equ     1121200
P_ARCHL         equ     1150440
P_GATER         equ     1178632
P_SIGNR         equ     1190576
P_STAIRR        equ     1192648
P_GATEL         equ     1208800
P_SIGNL         equ     1220744
P_STAIRL        equ     1222816
P_BIG_W         equ     1238968
P_BIG_I         equ     1273920
P_BIG_C         equ     1294024
P_BIG_K         equ     1320872
P_POOL          equ     1863904
; Which cubes a letter fills: a byte a layer, along x from the highest bit
cubes_W:    dc.b    $6C,$6C,$7C,$7C,$5E,$D6,$C6,$C6
cubes_I:    dc.b    $38,$38,$10,$10,$10,$10,$10,$3C
cubes_C:    dc.b    $38,$7C,$44,$C0,$C0,$44,$7E,$3C
cubes_K:    dc.b    $46,$4E,$4C,$78,$70,$58,$4C,$46
wick_poses:
        dc.l    1352224
        dc.l    1358064
        dc.l    1363648
        dc.l    1369416
        dc.l    1375328
        dc.l    1381160
        dc.l    1386784
        dc.l    1392664
        dc.l    1398704
        dc.l    1404512
        dc.l    1410352
        dc.l    1416448
        dc.l    1422344
        dc.l    1428000
        dc.l    1433784
        dc.l    1439528
        dc.l    1445264
        dc.l    1450920
        dc.l    1456704
        dc.l    1462440
        dc.l    1468176
        dc.l    1474248
        dc.l    1480512
        dc.l    1486056
        dc.l    1491496
        dc.l    1497192
        dc.l    1503024
        dc.l    1508648
        dc.l    1514048
        dc.l    1519560
        dc.l    1525240
        dc.l    1530816
        dc.l    1536664
        dc.l    1542488
        dc.l    1547904
        dc.l    1553400
        dc.l    1559168
        dc.l    1565216
        dc.l    1570992
        dc.l    1576352
        dc.l    1582080
        dc.l    1588000
        dc.l    1593664
        dc.l    1599432
        dc.l    1604936
        dc.l    1610832
        dc.l    1616752
        dc.l    1622816
        dc.l    1629056
        dc.l    1635064
        dc.l    1641000
        dc.l    1647096
        dc.l    1653440
        dc.l    1659520
        dc.l    1665448
        dc.l    1671656
        dc.l    1677400
        dc.l    1683224
        dc.l    1689152
        dc.l    1695144
        dc.l    1701104
        dc.l    1706936
        dc.l    1712784
        dc.l    1718688
        dc.l    1724568
        dc.l    1730832
        dc.l    1737144
        dc.l    1742576
        dc.l    1748144
        dc.l    1753888
        dc.l    1759872
        dc.l    1765600
        dc.l    1771152
        dc.l    1776856
        dc.l    1782712
        dc.l    1788360
        dc.l    1794216
        dc.l    1800000
        dc.l    1805616
        dc.l    1811104
        dc.l    1817008
        dc.l    1823112
        dc.l    1828952
        dc.l    1834576
        dc.l    1840448
        dc.l    1846592
        dc.l    1852472
        dc.l    1858200
flames:
        dc.l    1973664
        dc.l    1974744
        dc.l    1975920
        dc.l    1977048
        dc.l    1978224
        dc.l    1979248
        dc.l    1980184
        dc.l    1981152
        dc.l    1982072
        dc.l    1983320
        dc.l    1984704
        dc.l    1986032
        dc.l    1987384
        dc.l    1988600
        dc.l    1989704
        dc.l    1990872
        dc.l    1991976
        dc.l    1993024
        dc.l    1994160
        dc.l    1995248
        dc.l    1996408
        dc.l    1997440
        dc.l    1998376
        dc.l    1999368
        dc.l    2000296
        dc.l    2000888
        dc.l    2001552
        dc.l    2002184
        dc.l    2002856
        dc.l    2003496
        dc.l    2004056
        dc.l    2004648
        dc.l    2005200
        dc.l    2005888
        dc.l    2006664
        dc.l    2007400
        dc.l    2008168
        dc.l    2008880
        dc.l    2009528
        dc.l    2010200
        dc.l    2010856
        dc.l    2011488
        dc.l    2012144
        dc.l    2012808
        dc.l    2013496
        dc.l    2014088
        dc.l    2014640
        dc.l    2015224
        dc.l    2015792
        dc.l    2016120
        dc.l    2016464
        dc.l    2016808
        dc.l    2017176
        dc.l    2017504
        dc.l    2017808
        dc.l    2018128
        dc.l    2018424
        dc.l    2018800
        dc.l    2019224
        dc.l    2019632
        dc.l    2020040
        dc.l    2020416
        dc.l    2020752
        dc.l    2021104
        dc.l    2021440
        dc.l    2021760
        dc.l    2022112
        dc.l    2022432
        dc.l    2022768
        dc.l    2023080
        dc.l    2023368
        dc.l    2023664
fires_pieces:
        dc.l    2023936
        dc.l    2028744
        dc.l    2034064
        dc.l    2039144
        dc.l    2044424
        dc.l    2049224
        dc.l    2053496
        dc.l    2057944
drop:
        dc.l    1867488
rings:
        dc.l    1867872
        dc.l    1868576
        dc.l    1869648
        dc.l    1871216
        dc.l    1873408
        dc.l    1876368
panes:
        dc.l    1880144
        dc.l    1885352
shades:
        dc.l    1890560
        dc.l    1895752
        dc.l    1900944
        dc.l    1906136
        dc.l    1911328
        dc.l    1916536
        dc.l    1921744
        dc.l    1926952
        dc.l    1932160
        dc.l    1937368
        dc.l    1942576
        dc.l    1947784
        dc.l    1952992
        dc.l    1958160
        dc.l    1963328
        dc.l    1968496
bells:
        dc.l    535448
        dc.l    542120
        dc.l    549216
bats:
        dc.l    563752
        dc.l    566752
        dc.l    569448
        dc.l    572656
        dc.l    575480
        dc.l    578480
        dc.l    581176
        dc.l    584384
        dc.l    587208
blazes:
        dc.l    2062184
        dc.l    2078096
        dc.l    2095536
        dc.l    2113152
        dc.l    2129112
        dc.l    2143536
; The towers far away that answer, near to far: where their fires are, how large (sixteenths)
far_fires:
            dc.w    566,189,21
            dc.w    82,190,20
            dc.w    616,163,15
            dc.w    150,163,14
            dc.w    34,123,11
            dc.w    504,132,11
            dc.w    212,128,8
            dc.w    438,121,8
            dc.w    590,104,6
            dc.w    112,122,6
            dc.w    348,113,5
            dc.w    -1
