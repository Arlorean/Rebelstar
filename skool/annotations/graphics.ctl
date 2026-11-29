# Pictures drawn by SkoolKit from the snapshot's own data: nothing here is a
# copy of a bitmap, so the pictures stay right if the data is re-annotated.
#
# A map cell is an element id; #R$D2F0 + 3*id holds the address of its 32-byte
# tile (top-left, top-right, bottom-left, bottom-right characters) and its
# attribute.

D $C350 The whole map as the game draws it, 80 x 50 cells of 16 x 16 pixels (the game only ever shows 11 x 11 of them at once). The units are not on it yet: each arrives at the start of its round (#R$9E63). #HTML(#UDGARRAY#(160,scale=1(#FOR0,15999||k|(#PEEK($D2F0+3*#PEEK($C350+80*(k/320)+(k%160)/2))+256*#PEEK($D2F0+1+3*#PEEK($C350+80*(k/320)+(k%160)/2))+16*((k/160)%2)+8*(k%2)),#PEEK($D2F0+2+3*#PEEK($C350+80*(k/320)+(k%160)/2))|;||))(map))
D $D5F0 The map as fire mode sees it: a shot stops at the first pixel set here. #HTML(#UDGARRAY#(160,scale=1(#FOR0,15999||k|(#PEEK($D5F0+3*#PEEK($C350+80*(k/320)+(k%160)/2))+256*#PEEK($D5F0+1+3*#PEEK($C350+80*(k/320)+(k%160)/2))+16*((k/160)%2)+8*(k%2)),#PEEK($D5F0+2+3*#PEEK($C350+80*(k/320)+(k%160)/2))|;||))(map_fire_mode))
D $7603 #HTML(#UDGARRAY#(30,scale=2(#FOR0,659||k|(#PEEK($D2F0+3*#PEEK($7603+15*(k/60)+(k%30)/2))+256*#PEEK($D2F0+1+3*#PEEK($7603+15*(k/60)+(k%30)/2))+16*((k/30)%2)+8*(k%2)),#PEEK($D2F0+2+3*#PEEK($7603+15*(k/60)+(k%30)/2))|;||))(raiders_win))
D $76A8 #HTML(#UDGARRAY#(30,scale=2(#FOR0,659||k|(#PEEK($D2F0+3*#PEEK($76A8+15*(k/60)+(k%30)/2))+256*#PEEK($D2F0+1+3*#PEEK($76A8+15*(k/60)+(k%30)/2))+16*((k/30)%2)+8*(k%2)),#PEEK($D2F0+2+3*#PEEK($76A8+15*(k/60)+(k%30)/2))|;||))(raiders_lose))
