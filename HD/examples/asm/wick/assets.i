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
P_CASE          equ     292576
P_CASELOW       equ     342720
P_BOOKS         equ     372048
P_DESK          equ     378136
P_GLOBE         equ     411928
P_RUG           equ     418168
P_TRUNK         equ     443192
P_BOARDS0       equ     458800
P_BOARDS1       equ     470512
P_LOOSE         equ     482232
P_ROPE          equ     491536
P_BEAM          equ     514760
P_WALLR0        equ     546984
P_WALLR1        equ     577320
P_WALLR2        equ     607992
P_WALLR3        equ     638416
P_WALLR4        equ     668608
P_WALLR5        equ     699144
P_WALLR6        equ     729488
P_WALLR7        equ     758024
P_DOORR         equ     786216
P_ARCHR         equ     815568
P_WALLL0        equ     843760
P_WALLL1        equ     873032
P_WALLL2        equ     902840
P_WALLL3        equ     932856
P_WALLL4        equ     962968
P_WALLL5        equ     992784
P_WALLL6        equ     1022720
P_WALLL7        equ     1051256
P_DOORL         equ     1079448
P_ARCHL         equ     1108688
P_GATER         equ     1136880
P_SIGNR         equ     1148824
P_STAIRR        equ     1150896
P_GATEL         equ     1167048
P_SIGNL         equ     1178992
P_STAIRL        equ     1181064
P_BIG_W         equ     1197216
P_BIG_I         equ     1232168
P_BIG_C         equ     1252272
P_BIG_K         equ     1279120
P_POOL          equ     1822152
; Which cubes a letter fills: a byte a layer, along x from the highest bit
cubes_W:    dc.b    $6C,$6C,$7C,$7C,$5E,$D6,$C6,$C6
cubes_I:    dc.b    $38,$38,$10,$10,$10,$10,$10,$3C
cubes_C:    dc.b    $38,$7C,$44,$C0,$C0,$44,$7E,$3C
cubes_K:    dc.b    $46,$4E,$4C,$78,$70,$58,$4C,$46
wick_poses:
        dc.l    1310472
        dc.l    1316312
        dc.l    1321896
        dc.l    1327664
        dc.l    1333576
        dc.l    1339408
        dc.l    1345032
        dc.l    1350912
        dc.l    1356952
        dc.l    1362760
        dc.l    1368600
        dc.l    1374696
        dc.l    1380592
        dc.l    1386248
        dc.l    1392032
        dc.l    1397776
        dc.l    1403512
        dc.l    1409168
        dc.l    1414952
        dc.l    1420688
        dc.l    1426424
        dc.l    1432496
        dc.l    1438760
        dc.l    1444304
        dc.l    1449744
        dc.l    1455440
        dc.l    1461272
        dc.l    1466896
        dc.l    1472296
        dc.l    1477808
        dc.l    1483488
        dc.l    1489064
        dc.l    1494912
        dc.l    1500736
        dc.l    1506152
        dc.l    1511648
        dc.l    1517416
        dc.l    1523464
        dc.l    1529240
        dc.l    1534600
        dc.l    1540328
        dc.l    1546248
        dc.l    1551912
        dc.l    1557680
        dc.l    1563184
        dc.l    1569080
        dc.l    1575000
        dc.l    1581064
        dc.l    1587304
        dc.l    1593312
        dc.l    1599248
        dc.l    1605344
        dc.l    1611688
        dc.l    1617768
        dc.l    1623696
        dc.l    1629904
        dc.l    1635648
        dc.l    1641472
        dc.l    1647400
        dc.l    1653392
        dc.l    1659352
        dc.l    1665184
        dc.l    1671032
        dc.l    1676936
        dc.l    1682816
        dc.l    1689080
        dc.l    1695392
        dc.l    1700824
        dc.l    1706392
        dc.l    1712136
        dc.l    1718120
        dc.l    1723848
        dc.l    1729400
        dc.l    1735104
        dc.l    1740960
        dc.l    1746608
        dc.l    1752464
        dc.l    1758248
        dc.l    1763864
        dc.l    1769352
        dc.l    1775256
        dc.l    1781360
        dc.l    1787200
        dc.l    1792824
        dc.l    1798696
        dc.l    1804840
        dc.l    1810720
        dc.l    1816448
flames:
        dc.l    1931912
        dc.l    1932992
        dc.l    1934168
        dc.l    1935296
        dc.l    1936472
        dc.l    1937496
        dc.l    1938432
        dc.l    1939400
        dc.l    1940320
        dc.l    1941568
        dc.l    1942952
        dc.l    1944280
        dc.l    1945632
        dc.l    1946848
        dc.l    1947952
        dc.l    1949120
        dc.l    1950224
        dc.l    1951272
        dc.l    1952408
        dc.l    1953496
        dc.l    1954656
        dc.l    1955688
        dc.l    1956624
        dc.l    1957616
        dc.l    1958544
        dc.l    1959136
        dc.l    1959800
        dc.l    1960432
        dc.l    1961104
        dc.l    1961744
        dc.l    1962304
        dc.l    1962896
        dc.l    1963448
        dc.l    1964136
        dc.l    1964912
        dc.l    1965648
        dc.l    1966416
        dc.l    1967128
        dc.l    1967776
        dc.l    1968448
        dc.l    1969104
        dc.l    1969736
        dc.l    1970392
        dc.l    1971056
        dc.l    1971744
        dc.l    1972336
        dc.l    1972888
        dc.l    1973472
        dc.l    1974040
        dc.l    1974368
        dc.l    1974712
        dc.l    1975056
        dc.l    1975424
        dc.l    1975752
        dc.l    1976056
        dc.l    1976376
        dc.l    1976672
        dc.l    1977048
        dc.l    1977472
        dc.l    1977880
        dc.l    1978288
        dc.l    1978664
        dc.l    1979000
        dc.l    1979352
        dc.l    1979688
        dc.l    1980008
        dc.l    1980360
        dc.l    1980680
        dc.l    1981016
        dc.l    1981328
        dc.l    1981616
        dc.l    1981912
fires_pieces:
        dc.l    1982184
        dc.l    1986992
        dc.l    1992312
        dc.l    1997392
        dc.l    2002672
        dc.l    2007472
        dc.l    2011744
        dc.l    2016192
drop:
        dc.l    1825736
rings:
        dc.l    1826120
        dc.l    1826824
        dc.l    1827896
        dc.l    1829464
        dc.l    1831656
        dc.l    1834616
panes:
        dc.l    1838392
        dc.l    1843600
shades:
        dc.l    1848808
        dc.l    1854000
        dc.l    1859192
        dc.l    1864384
        dc.l    1869576
        dc.l    1874784
        dc.l    1879992
        dc.l    1885200
        dc.l    1890408
        dc.l    1895616
        dc.l    1900824
        dc.l    1906032
        dc.l    1911240
        dc.l    1916408
        dc.l    1921576
        dc.l    1926744
bells:
        dc.l    493696
        dc.l    500368
        dc.l    507464
bats:
        dc.l    522000
        dc.l    525000
        dc.l    527696
        dc.l    530904
        dc.l    533728
        dc.l    536728
        dc.l    539424
        dc.l    542632
        dc.l    545456
