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
P_ARCHR         equ     387016
P_WALLL0        equ     415208
P_WALLL1        equ     444480
P_WALLL2        equ     474288
P_WALLL3        equ     504304
P_WALLL4        equ     534416
P_DOORL         equ     564232
P_ARCHL         equ     592392
P_BIG_W         equ     620584
P_BIG_I         equ     655536
P_BIG_C         equ     675640
P_BIG_K         equ     702488
P_POOL          equ     1245520
; Which cubes a letter fills: a byte a layer, along x from the highest bit
cubes_W:    dc.b    $6C,$6C,$7C,$7C,$5E,$D6,$C6,$C6
cubes_I:    dc.b    $38,$38,$10,$10,$10,$10,$10,$3C
cubes_C:    dc.b    $38,$7C,$44,$C0,$C0,$44,$7E,$3C
cubes_K:    dc.b    $46,$4E,$4C,$78,$70,$58,$4C,$46
wick_poses:
        dc.l    733840
        dc.l    739680
        dc.l    745264
        dc.l    751032
        dc.l    756944
        dc.l    762776
        dc.l    768400
        dc.l    774280
        dc.l    780320
        dc.l    786128
        dc.l    791968
        dc.l    798064
        dc.l    803960
        dc.l    809616
        dc.l    815400
        dc.l    821144
        dc.l    826880
        dc.l    832536
        dc.l    838320
        dc.l    844056
        dc.l    849792
        dc.l    855864
        dc.l    862128
        dc.l    867672
        dc.l    873112
        dc.l    878808
        dc.l    884640
        dc.l    890264
        dc.l    895664
        dc.l    901176
        dc.l    906856
        dc.l    912432
        dc.l    918280
        dc.l    924104
        dc.l    929520
        dc.l    935016
        dc.l    940784
        dc.l    946832
        dc.l    952608
        dc.l    957968
        dc.l    963696
        dc.l    969616
        dc.l    975280
        dc.l    981048
        dc.l    986552
        dc.l    992448
        dc.l    998368
        dc.l    1004432
        dc.l    1010672
        dc.l    1016680
        dc.l    1022616
        dc.l    1028712
        dc.l    1035056
        dc.l    1041136
        dc.l    1047064
        dc.l    1053272
        dc.l    1059016
        dc.l    1064840
        dc.l    1070768
        dc.l    1076760
        dc.l    1082720
        dc.l    1088552
        dc.l    1094400
        dc.l    1100304
        dc.l    1106184
        dc.l    1112448
        dc.l    1118760
        dc.l    1124192
        dc.l    1129760
        dc.l    1135504
        dc.l    1141488
        dc.l    1147216
        dc.l    1152768
        dc.l    1158472
        dc.l    1164328
        dc.l    1169976
        dc.l    1175832
        dc.l    1181616
        dc.l    1187232
        dc.l    1192720
        dc.l    1198624
        dc.l    1204728
        dc.l    1210568
        dc.l    1216192
        dc.l    1222064
        dc.l    1228208
        dc.l    1234088
        dc.l    1239816
flames:
        dc.l    1355280
        dc.l    1356360
        dc.l    1357536
        dc.l    1358664
        dc.l    1359840
        dc.l    1360864
        dc.l    1361800
        dc.l    1362768
        dc.l    1363688
        dc.l    1364936
        dc.l    1366320
        dc.l    1367648
        dc.l    1369000
        dc.l    1370216
        dc.l    1371320
        dc.l    1372488
        dc.l    1373592
        dc.l    1374640
        dc.l    1375776
        dc.l    1376864
        dc.l    1378024
        dc.l    1379056
        dc.l    1379992
        dc.l    1380984
        dc.l    1381912
        dc.l    1382504
        dc.l    1383168
        dc.l    1383800
        dc.l    1384472
        dc.l    1385112
        dc.l    1385672
        dc.l    1386264
        dc.l    1386816
        dc.l    1387504
        dc.l    1388280
        dc.l    1389016
        dc.l    1389784
        dc.l    1390496
        dc.l    1391144
        dc.l    1391816
        dc.l    1392472
        dc.l    1393104
        dc.l    1393760
        dc.l    1394424
        dc.l    1395112
        dc.l    1395704
        dc.l    1396256
        dc.l    1396840
        dc.l    1397408
        dc.l    1397736
        dc.l    1398080
        dc.l    1398424
        dc.l    1398792
        dc.l    1399120
        dc.l    1399424
        dc.l    1399744
        dc.l    1400040
        dc.l    1400416
        dc.l    1400840
        dc.l    1401248
        dc.l    1401656
        dc.l    1402032
        dc.l    1402368
        dc.l    1402720
        dc.l    1403056
        dc.l    1403376
        dc.l    1403728
        dc.l    1404048
        dc.l    1404384
        dc.l    1404696
        dc.l    1404984
        dc.l    1405280
fires_pieces:
        dc.l    1405552
        dc.l    1410360
        dc.l    1415680
        dc.l    1420760
        dc.l    1426040
        dc.l    1430840
        dc.l    1435112
        dc.l    1439560
drop:
        dc.l    1249104
rings:
        dc.l    1249488
        dc.l    1250192
        dc.l    1251264
        dc.l    1252832
        dc.l    1255024
        dc.l    1257984
panes:
        dc.l    1261760
        dc.l    1266968
shades:
        dc.l    1272176
        dc.l    1277368
        dc.l    1282560
        dc.l    1287752
        dc.l    1292944
        dc.l    1298152
        dc.l    1303360
        dc.l    1308568
        dc.l    1313776
        dc.l    1318984
        dc.l    1324192
        dc.l    1329400
        dc.l    1334608
        dc.l    1339776
        dc.l    1344944
        dc.l    1350112
