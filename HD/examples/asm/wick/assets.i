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
P_ICE0          equ     232280
P_ICE1          equ     244920
P_RAFT          equ     257560
P_BARREL        equ     268064
P_TABLE         equ     280152
P_POT           equ     310888
P_CRENELX       equ     317856
P_CRENELY       equ     327296
P_PYRE          equ     336736
P_HATCH         equ     353280
P_CASE          equ     359608
P_CASELOW       equ     409752
P_BOOKS         equ     439080
P_DESK          equ     445168
P_GLOBE         equ     478960
P_RUG           equ     485200
P_TRUNK         equ     510224
P_BOARDS0       equ     525832
P_BOARDS1       equ     537544
P_LOOSE         equ     549264
P_ROPE          equ     558568
P_BEAM          equ     581792
P_WALLR0        equ     614016
P_WALLR1        equ     644352
P_WALLR2        equ     675024
P_WALLR3        equ     705448
P_WALLR4        equ     735640
P_WALLR5        equ     766176
P_WALLR6        equ     796520
P_WALLR7        equ     825056
P_DOORR         equ     853248
P_ARCHR         equ     882600
P_WALLL0        equ     910792
P_WALLL1        equ     940064
P_WALLL2        equ     969872
P_WALLL3        equ     999888
P_WALLL4        equ     1030000
P_WALLL5        equ     1059816
P_WALLL6        equ     1089752
P_WALLL7        equ     1118288
P_DOORL         equ     1146480
P_ARCHL         equ     1175720
P_GATER         equ     1203912
P_SIGNR         equ     1215856
P_STAIRR        equ     1217928
P_GATEL         equ     1234080
P_SIGNL         equ     1246024
P_STAIRL        equ     1248096
P_BIG_W         equ     1264248
P_BIG_I         equ     1299200
P_BIG_C         equ     1319304
P_BIG_K         equ     1346152
P_POOL          equ     1889184
; Which cubes a letter fills: a byte a layer, along x from the highest bit
cubes_W:    dc.b    $6C,$6C,$7C,$7C,$5E,$D6,$C6,$C6
cubes_I:    dc.b    $38,$38,$10,$10,$10,$10,$10,$3C
cubes_C:    dc.b    $38,$7C,$44,$C0,$C0,$44,$7E,$3C
cubes_K:    dc.b    $46,$4E,$4C,$78,$70,$58,$4C,$46
wick_poses:
        dc.l    1377504
        dc.l    1383344
        dc.l    1388928
        dc.l    1394696
        dc.l    1400608
        dc.l    1406440
        dc.l    1412064
        dc.l    1417944
        dc.l    1423984
        dc.l    1429792
        dc.l    1435632
        dc.l    1441728
        dc.l    1447624
        dc.l    1453280
        dc.l    1459064
        dc.l    1464808
        dc.l    1470544
        dc.l    1476200
        dc.l    1481984
        dc.l    1487720
        dc.l    1493456
        dc.l    1499528
        dc.l    1505792
        dc.l    1511336
        dc.l    1516776
        dc.l    1522472
        dc.l    1528304
        dc.l    1533928
        dc.l    1539328
        dc.l    1544840
        dc.l    1550520
        dc.l    1556096
        dc.l    1561944
        dc.l    1567768
        dc.l    1573184
        dc.l    1578680
        dc.l    1584448
        dc.l    1590496
        dc.l    1596272
        dc.l    1601632
        dc.l    1607360
        dc.l    1613280
        dc.l    1618944
        dc.l    1624712
        dc.l    1630216
        dc.l    1636112
        dc.l    1642032
        dc.l    1648096
        dc.l    1654336
        dc.l    1660344
        dc.l    1666280
        dc.l    1672376
        dc.l    1678720
        dc.l    1684800
        dc.l    1690728
        dc.l    1696936
        dc.l    1702680
        dc.l    1708504
        dc.l    1714432
        dc.l    1720424
        dc.l    1726384
        dc.l    1732216
        dc.l    1738064
        dc.l    1743968
        dc.l    1749848
        dc.l    1756112
        dc.l    1762424
        dc.l    1767856
        dc.l    1773424
        dc.l    1779168
        dc.l    1785152
        dc.l    1790880
        dc.l    1796432
        dc.l    1802136
        dc.l    1807992
        dc.l    1813640
        dc.l    1819496
        dc.l    1825280
        dc.l    1830896
        dc.l    1836384
        dc.l    1842288
        dc.l    1848392
        dc.l    1854232
        dc.l    1859856
        dc.l    1865728
        dc.l    1871872
        dc.l    1877752
        dc.l    1883480
flames:
        dc.l    1998944
        dc.l    2000024
        dc.l    2001200
        dc.l    2002328
        dc.l    2003504
        dc.l    2004528
        dc.l    2005464
        dc.l    2006432
        dc.l    2007352
        dc.l    2008600
        dc.l    2009984
        dc.l    2011312
        dc.l    2012664
        dc.l    2013880
        dc.l    2014984
        dc.l    2016152
        dc.l    2017256
        dc.l    2018304
        dc.l    2019440
        dc.l    2020528
        dc.l    2021688
        dc.l    2022720
        dc.l    2023656
        dc.l    2024648
        dc.l    2025576
        dc.l    2026168
        dc.l    2026832
        dc.l    2027464
        dc.l    2028136
        dc.l    2028776
        dc.l    2029336
        dc.l    2029928
        dc.l    2030480
        dc.l    2031168
        dc.l    2031944
        dc.l    2032680
        dc.l    2033448
        dc.l    2034160
        dc.l    2034808
        dc.l    2035480
        dc.l    2036136
        dc.l    2036768
        dc.l    2037424
        dc.l    2038088
        dc.l    2038776
        dc.l    2039368
        dc.l    2039920
        dc.l    2040504
        dc.l    2041072
        dc.l    2041400
        dc.l    2041744
        dc.l    2042088
        dc.l    2042456
        dc.l    2042784
        dc.l    2043088
        dc.l    2043408
        dc.l    2043704
        dc.l    2044080
        dc.l    2044504
        dc.l    2044912
        dc.l    2045320
        dc.l    2045696
        dc.l    2046032
        dc.l    2046384
        dc.l    2046720
        dc.l    2047040
        dc.l    2047392
        dc.l    2047712
        dc.l    2048048
        dc.l    2048360
        dc.l    2048648
        dc.l    2048944
fires_pieces:
        dc.l    2049216
        dc.l    2054024
        dc.l    2059344
        dc.l    2064424
        dc.l    2069704
        dc.l    2074504
        dc.l    2078776
        dc.l    2083224
drop:
        dc.l    1892768
rings:
        dc.l    1893152
        dc.l    1893856
        dc.l    1894928
        dc.l    1896496
        dc.l    1898688
        dc.l    1901648
panes:
        dc.l    1905424
        dc.l    1910632
shades:
        dc.l    1915840
        dc.l    1921032
        dc.l    1926224
        dc.l    1931416
        dc.l    1936608
        dc.l    1941816
        dc.l    1947024
        dc.l    1952232
        dc.l    1957440
        dc.l    1962648
        dc.l    1967856
        dc.l    1973064
        dc.l    1978272
        dc.l    1983440
        dc.l    1988608
        dc.l    1993776
bells:
        dc.l    560728
        dc.l    567400
        dc.l    574496
bats:
        dc.l    589032
        dc.l    592032
        dc.l    594728
        dc.l    597936
        dc.l    600760
        dc.l    603760
        dc.l    606456
        dc.l    609664
        dc.l    612488
blazes:
        dc.l    2087464
        dc.l    2103376
        dc.l    2120816
        dc.l    2138432
        dc.l    2154392
        dc.l    2168816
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
