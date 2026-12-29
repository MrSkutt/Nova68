# Your first game

In this chapter you make a game from an empty file: a ship that catches falling stars and keeps away from the rocks. It is made in eight small steps, in Basic, and it runs after every one of them. You need not have programmed before.

![The game when it is done.](figures/first-8.png)

## Before you begin

1. Choose **File → New Basic Game** in the editor. Call it *My First Game* and choose where its folder goes. (In NovaOS: **New → Basic Game**, which makes a folder named *untitled game*.)
2. Run it with **F5** (in NovaOS **Alt+X**) and play. This is where we are going. **Shift+F5** in the editor stops it, and so does closing the machine's window; in NovaOS **F12** does, which starts NovaOS again.
3. Look in the game's folder. Beside the program are four pictures: the ship, a star, a rock and an explosion. We will use them too.
4. Now begin your own: **File → New Basic Program**. Take away all that is in it, and save it as `mygame.bas` *in the same folder*, so that it finds the pictures.

Write what each step shows, run it, and change something before you go on. Should it not work, compare with ours: every step is a program of its own, and **File → Open Example → First Game** opens them (in NovaOS they are in `/examples/basic/firstgame`).

> **Good to know:** What stands after a `;` is a comment: it is for you, and Nova 68 does not read it. Capital and small letters are the same to Basic, and the spaces first on a line are only there to make the program easier to read. **F1** tells about the word the cursor is on.

## Step 1: a ship on the screen

```basic
SCREEN 320, 180
SPRITE LOAD 1, "ship_W16_H16_B2.png"
SPRITE HANDLE 1, 8, 8
SPRITE POS 1, 160, 150
```

![Four lines, and a ship.](figures/first-1.png)

- `SCREEN` chooses how many dots the screen has: 320 across and 180 down. Few dots are large dots, as on the computers of the eighties.
- A **sprite** is a picture that can be moved about on the screen by itself. There are 256 of them, and they are called by their numbers. `SPRITE LOAD` gives sprite 1 the picture of the ship. The file's name tells its size: 16 dots wide, 16 high, two pictures beside each other.
- `SPRITE HANDLE` says which point of the picture we hold it by. 8, 8 is its middle.
- `SPRITE POS` puts it at 160, 150. The first number counts from the left edge, the second **from the top**: a larger number is further down.

> **Try it:** Put the ship in the top left corner. Then add a second ship: sprite 2, with the same picture, somewhere else.

The program is `step1_ship.bas`.

## Step 2: fly it

A game does the same few things over and over, sixty times a second: it reads the keys, moves everything a little, and shows the picture. That is its **loop**. Here is the whole program again, now with one:

```basic
CONST ShipSpeed = 2.5

SCREEN 320, 180
SPRITE LOAD 1, "ship_W16_H16_B2.png"
SPRITE HANDLE 1, 8, 8

X = 160 : Y = 150
DO
  WAIT VBL
  INC T
  IF KEYSTATE("Left") THEN X = X - ShipSpeed
  IF KEYSTATE("Right") THEN X = X + ShipSpeed
  IF KEYSTATE("Up") THEN Y = Y - ShipSpeed
  IF KEYSTATE("Down") THEN Y = Y + ShipSpeed
  X = MAX(8, MIN(312, X))
  Y = MAX(24, MIN(172, Y))
  SPRITE POS 1, X, Y
  SPRITE FRAME 1, (T / 4) MOD 2
LOOP
```

![The ship goes where the arrows say.](figures/first-2.png)

- `X` and `Y` are **variables**: names for numbers that the program changes. They hold where the ship is. A `:` puts two commands on one line.
- Everything between `DO` and `LOOP` is done again and again.
- `WAIT VBL` waits until the screen has been drawn. That happens sixty times a second, so each turn of the loop is one **frame** of the game.
- `KEYSTATE("Left")` is true while the left arrow is held down. Then 2.5 is taken from X, and the ship is a little further to the left in the next frame. `CONST` gives the 2.5 a name, at the top of the program where it is easy to find.
- `MIN` gives the smaller of two numbers and `MAX` the larger. Together they stop the ship at the edges.
- `INC T` adds one to T: a clock that counts frames. `SPRITE FRAME` shows picture 0 or 1 of the ship, a new one every fourth frame, so its flame flickers. (`MOD 2` is what is left over when dividing by 2: 0, 1, 0, 1 …)

> **Try it:** Make the ship twice as fast. Then let it leave the screen on one side and come in on the other: in place of the line that keeps X between 8 and 312, `IF X > 312 THEN X = 8`, and the same for the other side.

The program is `step2_fly.bas`.

## Step 3: a star falls

The star is a sprite too, number 10. Put this before `X = 160 : Y = 150`:

```basic
IMAGE LOAD 2, "star_W16_H16_B4.png"
SPRITE 10, 0, 0, 2
SPRITE HANDLE 10, 8, 8
StarX = 100 : StarY = -16
```

and this last in the loop, before `LOOP`:

```basic
  StarY = StarY + 1.2
  IF StarY > 196 THEN StarX = 12 + RND(296) : StarY = -16
  SPRITE POS 10, StarX, StarY
  SPRITE FRAME 10, (T / 6) MOD 4
```

![The star is on its way down.](figures/first-3.png)

- `IMAGE LOAD` puts the picture in a bank, here bank 2, that many sprites can take their pictures from. We shall soon want more than one star.
- StarY begins at −16, just above the screen, and grows by 1.2 each frame: the star falls.
- When it is below the screen (at 196) it is put above it again, somewhere else: `RND(296)` is a number by chance, between 0 and 296. What stands after `THEN` on the line is done only when it is so, both commands.

> **Try it:** Let the star fall at a slant: add a little to StarX each frame as well.

The program is `step3_star.bas`.

## Step 4: many stars

With four stars we would need StarX1, StarX2, StarX3 … Instead we use an **array**: one name for a whole row of numbers. `StarX(1)` is where the first star is, `StarX(2)` the second, and `StarX(I)` the star whose number is in I.

First, how many there are, at the top:

```basic
CONST StarCount = 4
```

Then, in place of step 3's four lines before the loop:

```basic
IMAGE LOAD 2, "star_W16_H16_B4.png"
DIM StarX(StarCount), StarY(StarCount), StarV(StarCount)
FOR I = 1 TO StarCount
  SPRITE 10 + I, 0, 0, 2
  SPRITE HANDLE 10 + I, 8, 8
  GOSUB NewStar
NEXT
```

In place of its four lines in the loop:

```basic
  FOR I = 1 TO StarCount
    StarY(I) = StarY(I) + StarV(I)
    IF StarY(I) > 196 THEN GOSUB NewStar
    SPRITE POS 10 + I, StarX(I), StarY(I)
    SPRITE FRAME 10 + I, (T / 6 + I) MOD 4
  NEXT
```

And last in the program, after `LOOP`:

```basic
; Star I: somewhere above the screen, to fall in
NewStar:
  StarX(I) = 12 + RND(296)
  StarY(I) = -16 - RND(120)
  StarV(I) = 0.8 + RND(60) / 100
  RETURN
```

![Four stars, each at a speed of its own.](figures/first-4.png)

- `DIM` makes the arrays. StarV is each star's speed.
- `FOR I = 1 TO StarCount … NEXT` does what is between them four times, with I first 1, then 2, 3 and 4. The stars are sprites 11 to 14.
- `NewStar:` is a **label**, a name for a place in the program. `GOSUB NewStar` goes there, does what is there until `RETURN`, and comes back. We need a new star in two places, but write how it is made only once.

> **Try it:** Set StarCount to 10. Nothing else has to be changed: that is why it is a constant.

The program is `step4_stars.bas`.

## Step 5: catch them

Now it becomes a game: a star that the ship touches gives ten points. The points are to be written on the screen, so we begin with some colours. Add the lines around the first of these (the one with `SCREEN` is there already):

```basic
CONST StarPoints = 10

SCREEN 320, 180
DOUBLE BUFFER
PALETTE 1, $0A0C22                  ; the night sky
PALETTE 4, $FFFFFF                  ; white
PAPER 1
```

Make the stars a group, where they are made:

```basic
  SPRITE HANDLE 10 + I, 8, 8
  SPRITE GROUP 10 + I, "stars"
  GOSUB NewStar
```

Clear the screen first in each frame:

```basic
DO
  WAIT VBL
  INC T
  CLSG
```

And last in the loop, before `LOOP`:

```basic
  Caught = HITGROUP(1, "stars")
  IF Caught > 0 THEN
    Score = Score + StarPoints
    PLAY COIN
    I = Caught - 10
    GOSUB NewStar
  END IF

  INKG 4
  TEXT 4, 4, "SCORE " & Score
```

![Sixty points, and one more star just above the ship.](figures/first-5.png)

- `HITGROUP(1, "stars")` asks whether sprite 1, the ship, touches any sprite of the group. It gives that sprite's number, or 0 for none. It is exact: only where both pictures have dots do they touch.
- The star's own number is its sprite's less 10. It gets a new place above the screen, by the same NewStar as before.
- `PLAY COIN` is one of the sound effects that are there from the start. The others are `LASER`, `EXPLOSION`, `JUMP`, `BLIP`, `HIT` and `POWERUP`.
- `IF … THEN` with nothing after `THEN` goes on to `END IF`, over as many lines as you like.
- `TEXT` writes at a place on the screen, in the colour `INKG` chose. `&` puts a text and a number together. Score began as 0, as all variables do.
- A colour is written `$` and six digits: two each for red, green and blue, from 00 to FF. `PALETTE 4, $FFFFFF` makes colour 4 white, and `PAPER 1` makes colour 1 the background.
- `CLSG` wipes the screen before the score is written again. With `DOUBLE BUFFER` all of that is done on a hidden screen, which is shown when it is ready. Without it the text would flicker. The sprites are not on that screen, so `CLSG` does not touch them.

> **Try it:** Give a fast star more points: `Score = Score + INT(10 * StarV(I))`, once I has been given the star's number.

The program is `step5_catch.bas`.

## Step 6: rocks

A game needs something to be afraid of. The rocks are made as the stars were, so most of this you know already. More constants and colours:

```basic
CONST RockCount = 4
CONST StartLives = 3
```

```basic
PALETTE 5, $FFD23F                  ; gold
PALETTE 7, $FF5A5A                  ; red
```

After the stars are made, the rocks and the explosion are:

```basic
IMAGE LOAD 3, "rock_W16_H16_B1.png"
DIM RockX(RockCount), RockY(RockCount), RockV(RockCount), Turn(RockCount)
FOR I = 1 TO RockCount
  SPRITE 20 + I, 0, 0, 3
  SPRITE HANDLE 20 + I, 8, 8
  SPRITE GROUP 20 + I, "rocks"
  GOSUB NewRock
NEXT

IMAGE LOAD 4, "boom_W16_H16_B4.png"
SPRITE 30, 0, 0, 4
SPRITE HANDLE 30, 8, 8
SPRITE ZOOM 30, 200
SPRITE OFF 30
```

Before the loop, the ships you have:

```basic
Lives = StartLives
Safe = 60                           ; frames the ship cannot be hit
```

In the loop, after the ship has been moved:

```basic
  IF Safe > 0 THEN
    DEC Safe
    IF (Safe / 4) MOD 2 = 1 THEN SPRITE OFF 1 ELSE SPRITE ON 1
  END IF
```

After the stars have been moved:

```basic
  FOR I = 1 TO RockCount
    RockY(I) = RockY(I) + RockV(I)
    IF RockY(I) > 196 THEN GOSUB NewRock
    SPRITE POS 20 + I, RockX(I), RockY(I)
    SPRITE ROTATE 20 + I, T * Turn(I)
  NEXT
```

After a star caught, a rock that struck, and the explosion:

```basic
  Struck = 0
  IF Safe = 0 THEN Struck = HITGROUP(1, "rocks")
  IF Struck > 0 THEN
    DEC Lives
    PLAY EXPLOSION
    Boom = 24 : SPRITE POS 30, X, Y
    Safe = 120
    I = Struck - 20
    GOSUB NewRock
  END IF

  IF Boom > 0 THEN
    DEC Boom
    SPRITE FRAME 30, 3 - INT(Boom / 6)
    IF Boom = 0 THEN SPRITE OFF 30
  END IF
```

And from the score on, the end of the loop and what comes after it:

```basic
  INKG 5
  TEXT 252, 4, "SHIPS " & Lives
LOOP UNTIL Lives = 0

SPRITE OFF 1
INKG 7
TEXT 124, 80, "GAME OVER"
END
```

```basic
; Rock I: the same, a little faster, turning one way or the other
NewRock:
  RockX(I) = 12 + RND(296)
  RockY(I) = -16 - RND(160)
  RockV(I) = 1 + RND(80) / 100
  Turn(I) = RND(6) - 3
  RETURN
```

![Three ships left, and rocks among the stars.](figures/first-6.png)

- `Safe` counts down. Above 0 no rock can hit the ship, and it blinks. Without it one rock would take all three ships, a frame after another.
- `Boom` counts down too, through the explosion's four pictures. `SPRITE ZOOM 30, 200` shows them at twice their size.
- `SPRITE ROTATE` turns a sprite. Each rock has its own turn, up to 3 degrees a frame one way or the other.
- `LOOP UNTIL Lives = 0` goes on until the ships are gone. Then the program goes past it for the first time, and `END` ends it: without `END` it would go on into NewStar, where it has no business.

> **Try it:** Change StartLives, RockCount and ShipSpeed until the game is just hard enough. That is half of making a game.

The program is `step6_rocks.bas`.

## Step 7: a title, and another game

It is a game now, but it begins before you are ready and ends for good. A real one has a title, a game, *game over*, and then the title again. That is a loop too, around the whole of it:

```basic
DO
  GOSUB TitleScreen
  GOSUB PlayGame
  GOSUB GameOver
LOOP
```

Now the program has to be moved about a little. What sets a game up (from `X = 160 : Y = 150`) and the game's loop become a part of their own, `PlayGame`, after the `LOOP` above. At its beginning everything is as it should be for a new game: no points, three ships, new stars and rocks. So the two `GOSUB NewStar` and `GOSUB NewRock` where the sprites are made are taken away, and stand here instead:

```basic
; A game, until the last ship is lost
PlayGame:
  RANDOMIZE T
  X = 160 : Y = 150
  Score = 0 : Lives = StartLives
  Safe = 60                         ; frames the ship cannot be hit
  Boom = 0
  FOR I = 1 TO StarCount : GOSUB NewStar : NEXT
  FOR I = 1 TO RockCount : GOSUB NewRock : NEXT
  DO
    WAIT VBL
```

The loop goes on just as before, and ends so:

```basic
  LOOP UNTIL Lives = 0
  RETURN
```

The title goes before it. It has a loop of its own, which waits for Space:

```basic
; The title: the ship alone, until Space is pressed
TitleScreen:
  GOSUB HideAll
  SPRITE ON 1
  GOSUB LetGo
  REPEAT
    WAIT VBL
    INC T
    CLSG
    SPRITE POS 1, 160, 118 + SIN(T * 4) * 3
    SPRITE FRAME 1, (T / 4) MOD 2
    INKG 5 : TEXT Centre(Title$), 40, Title$
    INKG 6 : TEXT Centre("PRESS SPACE"), 146, "PRESS SPACE"
    IF KEYSTATE("Escape") THEN END
  UNTIL Fire()
  PLAY BLIP
  RETURN
```

![The title. The ship bobs up and down.](figures/first-7.png)

And after it, game over:

```basic
; Game over: how it went, until Space is pressed
GameOver:
  GOSUB HideAll
  GOSUB LetGo
  REPEAT
    WAIT VBL
    CLSG
    INKG 7 : TEXT Centre("GAME OVER"), 64, "GAME OVER"
    INKG 4 : TEXT Centre("SCORE " & Score), 84, "SCORE " & Score
    INKG 6 : TEXT Centre("PRESS SPACE"), 146, "PRESS SPACE"
  UNTIL Fire()
  GOSUB LetGo
  RETURN
```

Last in the program, the small parts they use:

```basic
; Every sprite away
HideAll:
  SPRITE OFF 1
  FOR I = 1 TO StarCount : SPRITE OFF 10 + I : NEXT
  FOR I = 1 TO RockCount : SPRITE OFF 20 + I : NEXT
  SPRITE OFF 30
  RETURN

; Waits until Space is let go, so that one press does not count twice
LetGo:
  REPEAT : WAIT VBL : UNTIL NOT Fire()
  RETURN

; Is Space, or a controller's A, held down?
FUNCTION Fire()
  RETURN KEYSTATE("Space") OR JOYSTATE(1, "A")
END FUNCTION

; Where a text begins for its middle to be the screen's: a letter is 8 dots wide
FUNCTION Centre(A$)
  RETURN 160 - LEN(A$) * 4
END FUNCTION
```

The game's name and one more colour are at the top:

```basic
Title$ = "MY FIRST GAME"
```

```basic
PALETTE 6, $5FE3FF                  ; cyan
```

- `Title$` ends in a `$`: it holds a text, not a number.
- `REPEAT … UNTIL` is a loop that ends when something is so.
- Chance is not quite chance: `RND` gives the same numbers in the same order each time the program starts. `RANDOMIZE T` begins somewhere else in them, depending on how long the title was shown, so no two games are alike.
- A **function** is a part that gives an answer. `Fire()` says whether Space is held, and `Centre("GAME OVER")` how far from the left the text is to begin.
- `SIN` goes slowly up and down between −1 and 1. Times 3 it bobs the ship three dots each way.

> **Try it:** `JOYSTATE(1, "Left")` is a controller's left, as `KEYSTATE("Left")` is the key. Let the ship be flown with a controller as well: `IF KEYSTATE("Left") OR JOYSTATE(1, "Left") THEN …`

The program is `step7_title.bas`. It is long now, so open it and see where each part has gone.

## Step 8: a sky, faster and faster, and the best score

Three things that make one want to play again.

**A sky.** Fifty dots fall behind it all, the slow ones darker, so that they seem further away. Two more colours, and before the first `DO`:

```basic
PALETTE 2, $3A4270                  ; far stars
PALETTE 3, $8890C0                  ; nearer ones
```

```basic
CONST SkyCount = 50
DIM SkyX(SkyCount), SkyY(SkyCount), SkyV(SkyCount)
FOR I = 1 TO SkyCount
  SkyX(I) = RND(320) : SkyY(I) = RND(180) : SkyV(I) = 0.2 + RND(100) / 100
NEXT
Speed = 1
```

And among the parts at the end:

```basic
; The sky: dots that fall, the slow ones darker
DrawSky:
  CLSG
  FOR J = 1 TO SkyCount
    SkyY(J) = SkyY(J) + Speed * SkyV(J)
    IF SkyY(J) > 180 THEN SkyY(J) = 0 : SkyX(J) = RND(320)
    INKG 2
    IF SkyV(J) > 0.6 THEN INKG 3
    IF SkyV(J) > 1.1 THEN INKG 4
    PLOT SkyX(J), SkyY(J)
  NEXT
  RETURN
```

It clears the screen itself, so it takes the place of all three `CLSG`: on the title, in the game and at game over.

```basic
    WAIT VBL
    INC T
    GOSUB DrawSky
```

**Faster and faster.** Every hundred points is a new level, and everything falls a quarter faster:

```basic
CONST LevelPoints = 100             ; points for each new level …
CONST Faster = 0.25                 ; … and how much faster it is
```

```basic
  Score = 0 : Lives = StartLives : Level = 1 : Speed = 1
```

The stars and the rocks fall at Speed times their own speed:

```basic
      StarY(I) = StarY(I) + Speed * StarV(I)
```

```basic
      RockY(I) = RockY(I) + Speed * RockV(I)
```

A star caught may be the one that makes a new level:

```basic
      I = Caught - 10
      GOSUB NewStar
      IF Score >= Level * LevelPoints THEN INC Level : Speed = Speed + Faster : PLAY POWERUP
```

And it is told, beside the score:

```basic
    INKG 6
    TEXT Centre("LEVEL " & Level), 4, "LEVEL " & Level
```

**The best score** is kept in a file beside the game, so that it is there tomorrow too. Before the first `DO`:

```basic
GOSUB LoadBest
```

On the title:

```basic
    INKG 4 : TEXT Centre("BEST " & Best), 166, "BEST " & Best
```

At game over:

```basic
GameOver:
  GOSUB HideAll
  Speed = 1
  NewBest = Score > Best
  IF NewBest THEN Best = Score : GOSUB SaveBest
```

```basic
    IF NewBest THEN INKG 5 : TEXT Centre("A NEW BEST!"), 100, "A NEW BEST!"
```

And among the parts at the end:

```basic
; The best score, in a file beside the game (the first time there is none)
LoadBest:
  Best = 0
  ON ERROR GOTO NoBest
  OPEN IN 1, "best.txt"
  INPUT #1, Best
  CLOSE 1
BestRead:
  ON ERROR GOTO 0
  RETURN
NoBest:
  RESUME BestRead

SaveBest:
  OPEN OUT 1, "best.txt"
  PRINT #1, Best
  CLOSE 1
  RETURN
```

- `OPEN IN` opens a file to read, `OPEN OUT` one to write. `INPUT #1` and `PRINT #1` read and write in it.
- The first time there is no file, which is an error, and an error would end the game. `ON ERROR GOTO NoBest` says: go there instead. `RESUME BestRead` goes on from there, with Best still 0.

> **Try it:** A ship more every fifth level: `IF Level MOD 5 = 0 THEN INC Lives`. Where should it stand?

The program is `step8_best.bas`: about 240 lines with its comments, and you know what each of them does.

## What you have made

It is, in all that matters, the game *New Basic Game* made for you at the beginning. Open that one again: its names are others here and there, but you will find your way in it.

The ship and the sounds are still ours, though. [The next chapter](13-make-it-your-own.md) is about making them yours, with a song, shots and a landscape, and about giving the game to a friend.

You have used what nearly every game is made of: a loop that runs once a frame, variables for where things are, arrays for many of the same kind, sprites that touch each other, counters that count down, and a title around it all. What else Basic can do is in [Part 4](41-basic.md): [graphics, sprites and tiles](42-basic-graphics.md), [sound and music](43-basic-sound.md), and [input and files](44-basic-input-files.md).
