# Sound effects. Every #AUDIO runs the game's own player (#R$A70F) on a
# definition in a simulator: a stub LD HL,definition / CALL $A70F is poked at
# $FF00, which the game never uses, and removed again by #POPS.

b $A5F3 Sound effects
D $A5F3 Each sound is read by #R$A712: repeats R, inner repeats M, delay D, a count N, then N pairs of (period, step). For each of R*M passes every tone waits period*D and toggles the speaker; after each M passes each period grows by its step (8-bit). So a sound is 4+2N bytes, and two sounds (#R$A677 and #R$A67D) start inside the one before them.
D $A5F3 All of them, with the game-over jingle and the fire line, are collected on the Sound effects page.
! $A609
! $A677
B $A5F3,8 #HTML(#PUSHS #POKES$FF00,33;$FF01,243;$FF02,165;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA5F3.wav) #POPS) Played when a unit takes a step (#R$794D). R=20 M=1 D=2 N=2.
@ $A5FB label=SoundA5FB
B $A5FB,14 #HTML(#PUSHS #POKES$FF00,33;$FF01,251;$FF02,165;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA5FB.wav) #POPS) The game-over jingle's drum roll, played 12 times (#R$75A4). R=9 M=1 D=1 N=5.
B $A609,14 #HTML(#PUSHS #POKES$FF00,33;$FF01,9;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA609.wav) #POPS) Played when a unit is hit (#R$7C3E). R=6 M=1 D=2 N=5.
@ $A617 label=SoundA617
B $A617,18 #HTML(#PUSHS #POKES$FF00,33;$FF01,23;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA617.wav) #POPS) Not played by any traced code. R=255 M=1 D=1 N=7.
@ $A629 label=SoundA629
B $A629,14 #HTML(#PUSHS #POKES$FF00,33;$FF01,41;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA629.wav) #POPS) Not played by any traced code. R=12 M=1 D=1 N=5.
@ $A637 label=SoundA637
B $A637,12 #HTML(#PUSHS #POKES$FF00,33;$FF01,55;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA637.wav) #POPS) Played when a key is accepted: the difficulty level (#R$607C), the human turn (#R$77B6), and the start of the game-over jingle (#R$75A4). R=40 M=1 D=1 N=4.
@ $A643 label=SoundA643
B $A643,10 #HTML(#PUSHS #POKES$FF00,33;$FF01,67;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA643.wav) #POPS) Played when an object is dropped (#R$9136). R=63 M=1 D=1 N=3.
@ $A64D label=SoundA64D
B $A64D,10 #HTML(#PUSHS #POKES$FF00,33;$FF01,77;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA64D.wav) #POPS) Played when an object is picked up (#R$944D). R=63 M=1 D=1 N=3.
@ $A657 label=SoundA657
B $A657,20 #HTML(#PUSHS #POKES$FF00,33;$FF01,87;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA657.wav) #POPS) Played when a unit is killed (#R$7AA2), and the end of the game-over jingle. R=70 M=1 D=1 N=8.
@ $A66B label=SoundA66B
B $A66B,12 #HTML(#PUSHS #POKES$FF00,33;$FF01,107;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA66B.wav) #POPS) Played when a weapon is loaded (#R$9DB2), and the game-over jingle. R=126 M=1 D=1 N=5.
B $A677,2 #HTML(#PUSHS #POKES$FF00,33;$FF01,119;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA677.wav) #POPS) Played when an object is put in use (#R$8FC6). It starts inside the sound before it. R=127 M=1 D=5 N=1.
@ $A679 label=SoundA679
B $A679,4 #HTML(#PUSHS #POKES$FF00,33;$FF01,121;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA679.wav) #POPS) Not played on its own; #R$A67D starts inside it. R=5 M=1 D=1 N=8.
@ $A67D label=SoundA67D
B $A67D,16 #HTML(#PUSHS #POKES$FF00,33;$FF01,125;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA67D.wav) #POPS) Played when the COFFEE TOKEN is used (#R$A3C3). It starts inside the sound before it. R=255 M=1 D=1 N=6.
@ $A68D label=SoundA68D
B $A68D,10 #HTML(#PUSHS #POKES$FF00,33;$FF01,141;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA68D.wav) #POPS) Played when the DROID KEY switches a droid off (#R$A355). R=255 M=1 D=2 N=3.
@ $A697 label=SoundA697
B $A697,12 #HTML(#PUSHS #POKES$FF00,33;$FF01,151;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA697.wav) #POPS) Played when the LAWN MOWER is used (#R$A3A5). R=30 M=1 D=5 N=4.
@ $A6A3 label=SoundA6A3
B $A6A3,12 #HTML(#PUSHS #POKES$FF00,33;$FF01,163;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA6A3.wav) #POPS) Played by the routine at #R$A551. R=255 M=1 D=3 N=4.
@ $A6AF label=SoundA6AF
B $A6AF,16 #HTML(#PUSHS #POKES$FF00,33;$FF01,175;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA6AF.wav) #POPS) Played when the COFFEE TOKEN is used (#R$A3C3). R=255 M=1 D=1 N=6.
@ $A6BF label=SoundA6BF
B $A6BF,14 #HTML(#PUSHS #POKES$FF00,33;$FF01,191;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA6BF.wav) #POPS) Part of the game-over jingle (#R$75A4). R=80 M=1 D=2 N=5.
@ $A6CD label=SoundA6CD
B $A6CD,16 #HTML(#PUSHS #POKES$FF00,33;$FF01,205;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA6CD.wav) #POPS) Played when a team's turn starts (#R$617C), and the game-over jingle. R=127 M=1 D=2 N=6.
@ $A6DD label=SoundA6DD
B $A6DD,12 #HTML(#PUSHS #POKES$FF00,33;$FF01,221;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA6DD.wav) #POPS) Played when a weapon is loaded (#R$9DB2), and the game-over jingle. R=255 M=1 D=2 N=4.
@ $A6E9 label=SoundA6E9
B $A6E9,8 #HTML(#PUSHS #POKES$FF00,33;$FF01,233;$FF02,166;$FF03,205;$FF04,15;$FF05,167 #AUDIO1,$FF00,$FF06(soundA6E9.wav) #POPS) Played when a unit is selected (#R$77E6). R=120 M=1 D=1 N=2.

# The whole game-over jingle, and the fire line's hiss (one call per pixel).
N $75A4 #HTML(#AUDIO1,$75A4,$75D4(game_over.wav))
N $A75B #HTML(#PUSHS #POKES$A758,1;$FF00,6;$FF01,60;$FF02,197;$FF03,205;$FF04,91;$FF05,167;$FF06,193;$FF07,16;$FF08,249 #AUDIO1,$FF00,$FF09(fire_line.wav) #POPS) Sixty pixels of a fire line, as a shot sounds while it travels.
