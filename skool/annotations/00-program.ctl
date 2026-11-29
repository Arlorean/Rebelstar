# What the program is: its entry points from BASIC, the stack below them, and
# the ROM routines and system variables it uses by name.

b $6000 Machine stack (CLEAR 24699 puts RAMTOP at $607B)
c $607C Initialise the game and choose the difficulty (RANDOMIZE USR 24700)
c $6144 Play one round (RANDOMIZE USR 24900, called forever by GO TO 5)

@ $6000 equ=KEY_SCAN=$028E
@ $6000 equ=KEY_TEST=$031E
@ $6000 equ=KEY_GET=$02BF
@ $6000 equ=CHARS=$5C36
@ $6000 equ=FLAGS2=$5C6A
@ $6000 equ=FRAMES=$5C78
