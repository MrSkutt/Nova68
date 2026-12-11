; Guess the number: INPUT, RND and a REPEAT loop.

INK 3 : PRINT "Guess the number between 1 and 100" : INK 14
Secret = INT(RND(100)) + 1
Tries = 0
REPEAT
  INPUT "Your guess: ", Guess
  INC Tries
  IF Guess < Secret THEN PRINT "Higher!"
  IF Guess > Secret THEN PRINT "Lower!"
UNTIL Guess = Secret
INK 10
PRINT "Right! It was "; Secret; ", found in "; Tries; " tries."
