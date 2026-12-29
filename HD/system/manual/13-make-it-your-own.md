# Make it your own

The game from [the last chapter](12-first-game.md) works, but its ship was drawn by somebody else and its sounds came ready-made. In this chapter you draw, make sounds, write a song and build a landscape, with the tools that come with Nova 68, and put it all in the game. There are only a few new lines of Basic in most of the parts; the shots in part 4 are the exception.

![The game when it is done: a ship of its own, shots, a saucer, and cliffs to fly between.](figures/own-5.png)

Go on with your own `mygame.bas`, in the folder it is in. Take the parts in their order, or only those you like: 1, 2 and 3 stand by themselves, 4 plays the sounds from 2, and 5 builds on 4.

> **Good to know:** You need not be able to draw or play. The pictures, the sounds, the song and the map you see here are in `/examples/basic/firstgame` too, with the five programs (**File → Open Example → First Game**, `your1_ship.bas` to `your5_cliffs.bas`). Copy one of the files to your folder and begin by changing it.

## 1: A ship of your own

Begin in the program. Give the ship's picture a new name, one that does not exist yet:

```basic
SPRITE LOAD 1, "myship_W16_H16_B2.png"
```

The name says what the picture is to be: 16 dots wide, 16 high, two of them beside each other. Now open the sprite editor, **Graphics → Sprite Editor…** (Shift+Cmd+E), and choose the ship under **Pictures in the program**. The sprite editor sees that there is no such file, and gives you an empty picture of the right size.

![The sprite editor, with the ship's two pictures at the right.](figures/tool-sprites.png)

1. Tick **Mirror draw**. What you draw on one side is drawn on the other as well, and that is half the work on a ship.
2. Choose a colour in the palette, and draw with the pencil. Begin with the outline, then fill it. The right side shows the ship small, as the game does.
3. Give it light and shade: a lighter colour along the edges at the top, a darker one at the bottom. It does more than many details.
4. Leave the rest empty (**T** in the palette is see-through). The sky is to be seen there.
5. When the first picture is done, press **Copy Frame**. A copy comes after it, and you are in it: draw a longer flame there. The empty picture that was the second is now the third. Go to it with **▶** and press **Delete**, so that there are two again, as the file's name says. **Play** shows them by turns, as the game does.
6. **Save**. The file is put where the program looks for it.

Run the game, and fly your own ship.

![A ship of our own. Yours will be another.](figures/own-1.png)

> **Try it:** The star, the rock and the explosion can be drawn in the same way. Give each of them a new name in the program first, so that you can go back to ours.

In NovaOS, **Apps → Graphics → Paint** draws. The program is `your1_ship.bas`.

## 2: Sounds of your own

Open **Music → Sound Effects…** (Shift+Cmd+J). It makes the short sounds a game needs, and you need no notes to do it.

![The sound workshop: the sounds of the game at the left, the one chosen drawn and with its sliders.](figures/tool-sounds.png)

1. Press **Coin** a few times. Each press makes a new sound of that kind. Stop when you like one.
2. **Mutate** changes it a little. **Undo** goes back if it was better before.
3. Write *Catch* in the field at the top: that is the sound's name.
4. Press **New** at the lower left for the next one, and make five in all: *Catch*, *Crash* (an **Explosion**), *Level* (a **Power-up**), *Start* (a **Blip**) and *Shot* (a **Laser**).
5. **Save** them as `mysounds.amostrk` in the game's folder. A file with many sounds in it is a **sound bank**.

In the program, tell which bank it is, right after the last `SPRITE OFF 30` and before `CONST SkyCount`:

```basic
TRACK SFX LOAD "mysounds.amostrk"
```

Then play your sounds in place of the ready-made ones. There are four of them, and `PLAY COIN` in the program is now:

```basic
      TRACK SFX "Catch", "C-4"
```

`PLAY POWERUP`, last on the line that begins a new level:

```basic
      IF Score >= Level * LevelPoints THEN INC Level : Speed = Speed + Faster : TRACK SFX "Level", "C-4"
```

`PLAY EXPLOSION`, when a rock hits:

```basic
      TRACK SFX "Crash", "C-4"
```

And `PLAY BLIP`, when a game begins:

```basic
  TRACK SFX "Start", "C-4"
```

- `TRACK SFX` plays a sound from the bank by its name. The name is to be written as it is in the bank.
- `"C-4"` is the note it is played at: C in the fourth octave, as you heard it in the workshop. `"C-5"` is an octave higher and `"C-3"` one lower.

> **Try it:** Let the star's sound climb with the level: `IF Level > 3 THEN TRACK SFX "Catch", "E-4" ELSE TRACK SFX "Catch", "C-4"`.

In NovaOS, **Apps → Music → Sound Effects** is the same workshop. The program is `your2_sounds.bas`.

## 3: A song

Open **Music → Tracker…** (Shift+Cmd+K). A **tracker** is how music was made on the home computers: the notes stand in columns and are played from the top down. It has much in it, but two of its buttons take you a long way.

![The tracker with our song. The drums are in the first four columns, the bass in the fifth.](figures/tool-tracker.png)

1. Set **Channels** to 6: four for the drums, one for the bass, and one for a tune.
2. **DRUMS** opens thirty drum patterns that are ready to use. Choose one, listen with **Space**, and press **WRITE IT** (Return) when you have the one you want.
3. **303** makes a bass line. **RANDOM** gives a new one each time, and it is heard with your drums. Go on until one of them makes you nod, and press **WRITE IT**.
4. What you have now is a **pattern**: a few seconds of music. Press **CLONE PATTERN** for a copy of it, and change the copy: another bass, or a tune of your own in channel 6. Choose an instrument from **LIBRARY…**, turn **EDIT** on, and play on the keyboard: the row from **Z** is one octave, the row from **Q** the next.
5. The list at the left, **ORDER**, says which patterns are played and in which order. **INS** puts in one more place. Ours is 0, 1, 1, 2, 1, 2.
6. **PLAY SONG**, and when you are content, **SAVE AS** `mysong` in the game's folder.

The tracker saves two files: `mysong.amostrk`, which is the song to go on working with, and `mysong.n68s`, which is the one a program plays. After the sound bank in the program:

```basic
TRACK LOAD "mysong.n68s"
TRACK LOOP 1
```

It begins when a game does, just before the game's loop:

```basic
  FOR I = 1 TO RockCount : GOSUB NewRock : NEXT
  TRACK PLAY
  DO
```

And it stops when the game is over:

```basic
  LOOP UNTIL Lives = 0
  TRACK STOP
  RETURN
```

- `TRACK LOOP 1` lets the song begin again when it has come to its end.
- `TRACK PLAY` starts it. It goes on by itself while the game runs: the loop need not think of it.
- The sound effects have voices of their own, so they do not cut the music off.

> **Good to know:** A game's music is heard for a long time, and behind other things. Let it be softer than you would have a song: each instrument has a volume of its own, and the sounds of the game are to be heard over them.

> **Try it:** Play the song on the title too. Where should `TRACK PLAY` stand then, and is `TRACK STOP` still needed?

In NovaOS, **Apps → Music → Tracker** has the same buttons in its menu *Song*. The program is `your3_song.bas`.

## 4: A shot, and something to shoot at

Up to now you could only get out of the way. This part is the largest: three shots, and a saucer that swings across the sky. Draw two more pictures: `shot_W4_H8_B1.png`, a small flame of 4 by 8 dots, and `saucer_W16_H16_B2.png`, two pictures of 16 by 16 with its lamps lit by turns.

First, three more numbers at the top of the program:

```basic
CONST ShotCount = 3
CONST RockPoints = 5
CONST SaucerPoints = 50
```

After the explosion's lines (`SPRITE OFF 30`), the new sprites:

```basic
IMAGE LOAD 5, "shot_W4_H8_B1.png"
DIM ShotX(ShotCount), ShotY(ShotCount)
FOR I = 1 TO ShotCount
  SPRITE 40 + I, 0, 0, 5
  SPRITE HANDLE 40 + I, 2, 4
  SPRITE OFF 40 + I
NEXT

SPRITE LOAD 50, "saucer_W16_H16_B2.png"
SPRITE HANDLE 50, 8, 8
SPRITE GROUP 50, "rocks"            ; as hard as a rock
```

- The shots are sprites 41, 42 and 43. They are made as the stars were, with one picture for all of them. Where each one is stands in the arrays `ShotX` and `ShotY`; a shot whose `ShotY` is 0 is not flying.
- The saucer is sprite 50. As it is in the group *rocks*, the game already knows what is to happen when the ship meets it.

When a game begins, no shot is flying and the saucer is on its way:

```basic
  FOR I = 1 TO RockCount : GOSUB NewRock : NEXT
  FOR I = 1 TO ShotCount : ShotY(I) = 0 : NEXT
  GOSUB NewSaucer
  TRACK PLAY
```

In the game's loop, after the rocks have been moved:

```basic
    SaucerY = SaucerY + Speed
    IF SaucerY > 196 THEN GOSUB NewSaucer
    SPRITE POS 50, 160 + SIN(T * 2) * 90, SaucerY
    SPRITE FRAME 50, (T / 8) MOD 2

    IF Reload > 0 THEN DEC Reload
    IF Fire() AND Reload = 0 THEN GOSUB Shoot
    FOR I = 1 TO ShotCount
      IF ShotY(I) > 0 THEN GOSUB MoveShot
    NEXT
```

- `SIN` is a wave. As its number grows, it goes softly from 0 to 1, back to 0, to −1 and to 0 again, and one turn takes 360. So the saucer swings 90 dots to each side of 160, the middle of the screen.
- `Reload` counts down to the next shot. Without it, all three would leave in the same moment.
- `Fire()` is true while Space is held down, or the button of a controller.

A ship can now be lost, and a rock can go, in more than one way. What happens then is best written once, in a part of its own. So the piece that begins with `IF Struck > 0 THEN` becomes shorter, and the line that begins a new level moves out from the star's piece and stands after it, as shots give points too:

```basic
    IF Struck > 0 THEN
      GOSUB Crash
      Hit = Struck : GOSUB Gone
    END IF
    IF Score >= Level * LevelPoints THEN INC Level : Speed = Speed + Faster : TRACK SFX "Level", "C-4"
```

And here are the new parts. They stand among the others at the end, before `GameOver`:

```basic
; The ship is hit
Crash:
  DEC Lives
  TRACK SFX "Crash", "C-4"
  Boom = 24 : SPRITE POS 30, X, Y
  Safe = 120
  RETURN

; Fires the first shot that is not already flying
Shoot:
  FOR I = 1 TO ShotCount
    IF ShotY(I) = 0 AND Reload = 0 THEN
      ShotX(I) = X : ShotY(I) = Y - 12
      Reload = 12                   ; frames before the next
      TRACK SFX "Shot", "C-4"
    END IF
  NEXT
  RETURN

; Shot I flies on, until it is off the screen or hits something
MoveShot:
  ShotY(I) = ShotY(I) - 5
  IF ShotY(I) < 12 THEN ShotY(I) = 0 : SPRITE OFF 40 + I : RETURN
  SPRITE POS 40 + I, ShotX(I), ShotY(I)
  Hit = HITGROUP(40 + I, "rocks")
  IF Hit = 0 THEN RETURN
  ShotY(I) = 0 : SPRITE OFF 40 + I
  TRACK SFX "Crash", "C-4"
  Boom = 24 : SPRITE POS 30, SPRITE#X(Hit), SPRITE#Y(Hit)
  IF Hit = 50 THEN Score = Score + SaucerPoints ELSE Score = Score + RockPoints
  GOSUB Gone
  RETURN

; The rock or the saucer that is sprite Hit is gone: another one comes
Gone:
  IF Hit = 50 THEN
    GOSUB NewSaucer
  ELSE
    J = I                           ; I may be in use: it is put back
    I = Hit - 20
    GOSUB NewRock
    I = J
  END IF
  RETURN

; The saucer: far above the screen, so that it comes now and then
NewSaucer:
  SaucerY = -100 - RND(300)
  RETURN
```

- `HITGROUP(40 + I, "rocks")` is the same question as the ship asks: which sprite of the group is this one touching? The answer is its number, or 0.
- `SPRITE#X(Hit)` and `SPRITE#Y(Hit)` tell where that sprite is, so that the explosion comes there.
- In `Gone`, look at `J`. `MoveShot` is called from a loop that counts with `I`, and `NewRock` wants the rock's number in `I`. If we only wrote over it, the loop would lose its place. So it is kept in `J` and put back. Mistakes of this kind are among the hardest to find, in games large and small.

At last, `HideAll` hides the new sprites too:

```basic
  FOR I = 1 TO ShotCount : SPRITE OFF 40 + I : NEXT
  SPRITE OFF 30
  SPRITE OFF 50
```

![Two shots on their way, and one that has hit.](figures/own-4.png)

> **Try it:** Let the saucer take three hits. You need a variable that counts them, and a line in `MoveShot` and one in `NewSaucer`.

The program is `your4_shots.bas`.

## 5: Cliffs to fly between

The sky is a picture that the program draws, dot by dot. A landscape is built in another way: from **tiles**, small square pictures that are laid beside each other as on a bathroom wall. Eight tiles are enough for these cliffs, and the machine moves the whole landscape at once.

Draw the tiles first, in the sprite editor: `cliffs_tiles.png`, with pictures of 16 by 16 beside each other. Ours are rock, rock with a crystal, the left and the right edge, and slanting edges for where the cliffs get wider and narrower. Or take ours.

Then write in the program, before `TRACK SFX LOAD`:

```basic
SCREEN SELECT 1
TILE LOAD "cliffs_tiles.png", 16
MAP LOAD "cliffs.amosmap"
TILE DRAW 0, 0
CONST MapHeight = 512               ; 32 tiles of 16 dots
```

Now open **Graphics → Map Editor…** (Shift+Cmd+M) and choose the map under **From the program**. It is not there yet, so you get an empty one, with your tiles at the left.

![The map editor. The whole map is 32 tiles high, nearly three screens.](figures/tool-map.png)

1. Make the map 20 wide and 32 high (**Map**, then **Resize**). 20 tiles of 16 dots are 320: as wide as the screen.
2. Click a tile and draw with it. The right button takes away. Leave the middle empty: that is where the game is.
3. Let the uppermost row go together with the lowest, as the map begins again when it has come to its end.
4. **Save**.

- The screen has layers, one behind the other. The program's own drawing (the sky, the score) is at the back, before it are two layers of tiles, 1 and 2, and then come the sprites. `SCREEN SELECT 1` chooses the layer the next lines are about.
- `TILE LOAD` reads the tiles and their size, `MAP LOAD` the map, and `TILE DRAW` shows it.

The landscape moves as fast as everything else, so it belongs in `DrawSky`:

```basic
DrawSky:
  Way = Way - Speed
  IF Way < 0 THEN Way = Way + MapHeight
  SCROLL 1, 0, Way
  CLSG
```

- `SCROLL 1, 0, Way` shows layer 1 from the point 0, Way. As `Way` gets smaller, we see parts further and further up in the map, and that looks as if we were flying forward. At the top we go on from the bottom.

And the cliffs are hard. After the piece with `Struck`:

```basic
    IF Safe = 0 AND TILE(1, X, (Y + Way) MOD MapHeight) >= 0 THEN GOSUB Crash
```

- `TILE(1, x, y)` tells which tile there is at a point of layer 1, or −1 if it is empty. The ship is at X, Y on the *screen*; in the map that is `Way` further down.

The rest is to keep the stars and the rocks between the cliffs, and the score where it can be read. The tiles are in front of the text, so it moves in from the edges. In `NewStar` and `NewRock`:

```basic
  StarX(I) = 44 + RND(232)
```

```basic
  RockX(I) = 44 + RND(232)
```

And in the game's loop:

```basic
    TEXT 40, 4, "SCORE " & Score
```

```basic
    TEXT 224, 4, "SHIPS " & Lives
```

> **Try it:** Make a second landscape for layer 2, some thin clouds perhaps, and scroll it twice as fast. Things that are nearer seem to move faster, and suddenly the picture has depth.

In NovaOS, **Apps → Graphics → Map Editor** draws maps. The program is `your5_cliffs.bas`.

## 6: Give it to someone

A game is done when somebody else has played it. There are three ways to give it away, all in the menu *File* of the editor, with your program in front:

- **Share as a Link…** makes a link to send. Whoever opens it plays the game in the browser. The whole game is in the link itself, song and all (ours is about eleven thousand letters long), so nothing is put on a server.
- **Export as App…** makes a program for macOS, Windows or Linux that starts the game at once. The one who gets it need not have Nova 68.
- **Export for the Web…** makes a page for a web site, or for a place where games are shown, such as itch.io.

> **Good to know:** An app takes the files beside your program with it, and `best.txt` may be one of them. Then your best score is there to beat from the start. Would you rather begin from nothing, delete the file before you export.

And then sit beside them and say nothing. See where they get stuck, what they never notice, and what they laugh at. It is the best way there is to learn what to change.

## Where to go from here

- **A game of another kind.** Look at the ones that come with Nova 68: **File → Open Example** has them with their source, and [Examples](51-examples.md) tells what each of them shows.
- **More of Basic.** [Graphics, sprites and tiles](42-basic-graphics.md) and [Sound and music](43-basic-sound.md) have all the commands you have met here, and many more.
- **Two players.** The game already reads a controller. Two ships, two scores: you know everything you need.
- **Assembler.** *New Assembler Game* makes the same game as *New Basic Game*, in the machine's own language. When you know a game well in one language, it is a good way into another: [Part 2](20-part-2.md) begins from the beginning.
