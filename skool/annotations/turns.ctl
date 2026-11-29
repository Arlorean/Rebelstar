# Turn flow, unit deployment, start-of-turn recovery, opportunity fire and
# victory conditions.  See Docs/turns.md.

# ---------------------------------------------------------------------------
# Initialisation and difficulty ($607C, RANDOMIZE USR 24700)
# ---------------------------------------------------------------------------
c $607C Initialise and choose the difficulty level
D $607C Entered from BASIC line 4 (RANDOMIZE USR 24700). Clears the screen, asks WHAT DIFFICULTY LEVEL DO YOU WANT? (PRESS 1 TO 8) and waits for a key 1-8.
D $607C Level 8 leaves every unit in play. For level L the first 4*(8-L) entries of #R$60D1 are applied: each points at the arrival-round byte (+$1D) of a unit record, which is set to $FF so that unit never deploys (rounds stop at 80). Units of both sides are removed, mostly Operatives.
@ $607C label=InitGameAndChooseDifficulty
C $607C Clear the screen (pixels and attributes)
C $607F FLAGS2: caps lock on
C $608F Item name 110: WHAT DIFFICULTY LEVEL
C $609F Item name 111: DO YOU WANT? (PRESS 1 TO 8)
@ $60A4 label=WaitForDifficultyKey
C $60A4 KEY_GET: wait for a key
C $60A7 Accept only '1'..'8'
C $60B7 B=key ('1'..'8')
C $60B8 A=8-level
C $60BB Level 8: nothing removed
C $60BC A=4*(8-level) units to remove
C $60C1 Walk the removal table
@ $60C4 label=RemoveUnitForDifficulty
C $60C9 Arrival round := $FF (never arrives)

b $60D1 Difficulty removal table
D $60D1 28 pointers to the arrival-round byte (+$1D) of unit records, in removal order. Four entries are used per difficulty level below 8, so level 7 removes the first 4 (Master droid 250, Patrol droid 241, Sentry droid 224, Raider Nelson Smith 213) and level 1 removes all 28 (7 Raiders and 21 Operatives).
@ $60D1 label=DifficultyRemovalTable
W $60D1,56,8 Pointers to unit+$1D
B $6109,59,8 Unused

# ---------------------------------------------------------------------------
# Game step ($6144, RANDOMIZE USR 24900: GO TO 5)
# ---------------------------------------------------------------------------
c $6144 Game step: play one round
D $6144 Entered from BASIC line 5 (RANDOMIZE USR 24900: GO TO 5), so this runs once per round, forever, until #R$7532 ends the game with JP 0.
D $6144 On the very first call (round counter #R$77B5 = 0) the units of both teams with arrival round 0 are deployed. Then the view is drawn, #R$774D checks for the Raiders' second wave and #R$617C plays the round.
@ $6144 label=GameStep
C $6149 Round counter
C $614D Not the first call
C $614F Deploy round-0 Raiders...
C $6157 ...and round-0 Operatives
@ $6164 label=GameStepDraw
C $6164 Draw the border round the view
C $6167 Draw the 11x11 map view
C $616A Second wave triggered?
C $616D Play the round (both teams)
C $6170 Restore CHARS for BASIC

c $617C Play one round (each team's turn)
D $617C Increments the round counter #R$77B5, then for each of the #R$8C64 (2) teams in turn: shows THE RAIDERS / THE OPERATIVES, does the start-of-turn recovery for every unit of that team (AP, stamina, opportunity fire flag), deploys units arriving this round (#R$9E63), runs the turn (human player #R$77B6 for team 0, computer AI #R$6415 for team 1) and finally checks for the end of the game (#R$7532).
D $617C Recovery, per unit with AP max (+$06) not 0. T=2*APmax, halved if wounded. S=MIN(2*AP spent last turn (+$22), T). Stamina (+$21, max +$20) changes by ROUND((T-S)/(+$24)) - ROUND(S/(+$23)), clamped to 0..max. Then T is halved again if stamina is below 32, and AP (+$07) := T/2. AP spent := 0; bits 6 and 7 (opportunity fire) of +$27 are cleared.
@ $617C label=PlayRound
C $617C B=number of teams (2)
C $6180 Team 0 (Raiders) first
C $6185 Next round
@ $6189 label=PlayTeamTurn
C $618A Only the Raiders have an opportunity fire buffer
C $6190 B=team+1
C $6192 HL=$B220+$1F4*(team+1) = #R$B414
C $619B Opportunity fire buffer pointer
C $61A3 Fill the 500-byte buffer with $FF (empty)
C $61AA 166 cells (3 bytes each) may be watched this turn
C $61AF Announce THE RAIDERS / THE OPERATIVES
C $61C5 All 55 units
@ $61CC label=RecoverUnitLoop
C $61D3 Team
C $61DA Not this team's unit
C $61DD Stamina delta := 0
C $61E2 AP max
C $61E6 Units with no AP max are skipped
C $61E9 T=2*APmax
C $61EE Wounded flag needs the current unit
C $61F2 S=2*AP spent last turn
C $61F6 Is the unit wounded?
C $61FF Wounded: T=T/2
@ $6204 label=ClampSpentToBudget
C $620B S=MIN(S,T)
@ $6211 label=CalculateStaminaChange
C $6211 C=ROUND(S/stamina cost divisor (+$23))
C $621B Stamina delta = -C
C $6220 A=T-S (unspent)
C $6227 C=ROUND((T-S)/stamina recovery divisor (+$24))
C $622E Stamina delta += C
C $6233 Adjust stamina (+$20 max, +$21 current)
C $623B Stamina below 32 (FEEBLE)?
C $6242 Yes: T=T/2
@ $6247 label=SetNewActionPoints
C $6247 AP := T/2
C $624F AP spent := 0
C $6254 Clear bit 6 of the status flags
C $6258 Clear the opportunity fire flag
@ $625C label=RecoverNextUnit
C $6265 Pause before the turn starts
C $6275 Start-of-turn sound
C $627B Cursor mode menu
C $6281 Deploy this team's units arriving this round
C $6287 Whose turn?
C $628D Team 1: the computer (Operatives)
@ $6292 label=HumanTurn
C $6292 Team 0: the human player (Raiders)
@ $6295 label=EndTeamTurn
C $6295 Game over? (does not return if so)
C $6298 Next team

# ---------------------------------------------------------------------------
# End of the game
# ---------------------------------------------------------------------------
b $7530 Map scan pointer
@ $7530 label=GameOverMapScanPointer
W $7530,2

c $7532 Check for the end of the game
D $7532 Called at the end of every team's turn. The game ends (picture, jingle, key press, then JP 0 resets the Spectrum):
D $7532 Operatives win if the round counter has reached 80 or no Raider unit (team 0) is anywhere on the map.
D $7532 Raiders win if at least one Raider is on the map and the ISAAC COMP ($72) at map column 38, row 13 ($C786) has been destroyed.
@ $7532 label=CheckForGameOver
C $7532 Round counter
C $7535 Round 80 reached: Operatives win
C $7539 Scan the whole 80x50 map
@ $753F label=ScanMapForRaiders
C $7543 Units are $C8-$FF
C $754A Team
C $754E A Raider is still alive
@ $7550 label=ScanNextCell
C $755B Reached the end of the map ($D2F0)?
@ $755F label=OperativesWin
C $755F Clear the screen
C $7562 Operatives' victory picture
C $756E Wait for a key...
C $7574 ...and reset the Spectrum
@ $7577 label=CheckIsaacComputer
C $7577 Map column 38, row 13
C $757B Is the ISAAC COMP still there?
C $757D Yes: the game continues
@ $757E label=RaidersWin
C $7581 Raiders' victory picture
C $7593 Reset the Spectrum

c $7596 Clear the screen
D $7596 Zeroes all 6912 bytes of screen pixels and attributes.
@ $7596 label=ClearScreen

c $75A4 Play the game-over jingle
@ $75A4 label=PlayGameOverJingle

b $75D5 Game over picture pointer
@ $75D5 label=GameOverPicturePointer
W $75D5,2

c $75D7 Draw a game-over picture
D $75D7 Draws 165 map tiles (15 wide, 11 high) from the table pointed to by #R$75D5, using the normal 2x2-character tile drawing routine.
@ $75D7 label=DrawGameOverPicture

b $7603 Raiders' victory picture
D $7603 "RAIDERS WIN": 15x11 map-element ids drawn by #R$75D7 when ISAAC COMP has been destroyed (#R$7532).
@ $7603 label=RaidersVictoryPicture
B $7603,165,15

b $76A8 Operatives' victory picture
D $76A8 "RAIDERS LOSE": 15x11 map-element ids drawn by #R$75D7 at round 80 or when no Raider is left (#R$7532).
@ $76A8 label=OperativesVictoryPicture
B $76A8,165,15

# ---------------------------------------------------------------------------
# Raiders' second wave
# ---------------------------------------------------------------------------
c $774D Release the Raiders' second wave
D $774D Called once per round from #R$6144. While any of the three DEFENCE LASERs ($2A) at map row 45, columns 27, 46 and 61 still stands this does nothing.
D $774D Once all three are destroyed, every Raider whose arrival round (+$1D) is 100 or more gets arrival round := (+$1D - 100) + current round, so units coded 100+k land k rounds later (Topper Henley and Obiwan Kenobi k=2, Zeera Camay k=4).
D $774D Note: the test is repeated every round and $FF (a unit removed by the difficulty level) also passes it, so in theory a removed Raider can end up with a reachable arrival round if the lasers fall early (before round 13).
@ $774D label=CheckSecondWaveTrigger
C $774D DEFENCE LASER at column 27, row 45
C $7753 DEFENCE LASER at column 46, row 45
C $7759 DEFENCE LASER at column 61, row 45
C $775F All 55 units
@ $7766 label=SecondWaveUnitLoop
C $776D Raiders only
C $7773 Arrival round
C $7776 Held back (100 or more)?
C $777A Arrival := +$1D - 100 + round
@ $7786 label=SecondWaveNextUnit

b $778E Team scores
D $778E A 16-bit score per team, added to when a unit is killed or scenery destroyed (#R$9D66). Nothing in the game reads it back.
@ $778E label=TeamScores
W $778E,4,4 Raiders, Operatives
B $7792,8 Unused

b $77B5 Round counter
D $77B5 Incremented at the start of each round by #R$617C. Unit arrival rounds (+$1D) are compared with it; the game ends when it reaches 80.
@ $77B5 label=RoundCounter

c $77B6 Human player's turn
D $77B6 The cursor-mode key loop for the Raiders: S=select, 0=end turn, N=next unit, I=info, J=centre. Returns when 0 is pressed.
@ $77B6 label=HumanPlayerTurn
@ $77DF label=EndHumanTurn

c $7885 Draw the cursor-mode menu
@ $7885 label=DrawCursorModeMenu

c $79CB Wait for a key press
D $79CB Waits until a key is pressed, stirring the random number generator while it waits.
@ $79CB label=WaitForKeyPress

c $8370 Draw the border round the map view
@ $8370 label=DrawViewBorder

b $8C64 Number of teams
@ $8C64 label=NumberOfTeams

b $8CD8 Turn AP budget (x2)
D $8CD8 Used by #R$617C: twice the AP a unit will get this turn.
@ $8CD8 label=TurnActionPointBudgetX2

# ---------------------------------------------------------------------------
# Carried weight, burdened and wounded
# ---------------------------------------------------------------------------
b $936B Carried weight
@ $936B label=CarriedWeight

c $93AC Sum the weight of the objects carried
D $93AC Adds byte +$08 (weight) of the object-table entry for each of the four carry slots (+$15, +$17, +$19, +$1B) of the current unit into #R$936B.
@ $93AC label=SumCarriedWeight

c $93DD Is a new object too heavy to carry?
D $93DD Returns NZ (too heavy) if carried weight + weight of object #R$90FC is at least 2*strength (+$11).
@ $93DD label=IsObjectTooHeavy_NZ

c $9400 Update the burdened flag
D $9400 A unit is BURDENED when its carried weight is at least its strength (+$11). Burdened units pay double AP for movement.
@ $9400 label=UpdateBurdenedFlag

c $950E Update the wounded flag
D $950E A unit is WOUNDED when constitution (+$09) is below its wound threshold (+$0A). Wounded units get half AP at the start of their turn.
@ $950E label=UpdateWoundedFlag

# ---------------------------------------------------------------------------
# Stat helpers
# ---------------------------------------------------------------------------
b $9D65 Team whose score is being added to
@ $9D65 label=ScoreTeam

c $9D66 Add A to a team's score
D $9D66 TeamScores[ScoreTeam] += A (16-bit). See #R$778E.
@ $9D66 label=AddToTeamScore

b $9D7F Stat delta
D $9D7F Signed amount for #R$9D81.
@ $9D7F label=StatDelta

b $9D80 Stat offset
D $9D80 Offset of a (max, current) byte pair in a unit record for #R$9D81: $06 AP, $08 constitution, $0B morale, $20 stamina.
@ $9D80 label=StatOffset

c $9D81 Adjust a unit stat
D $9D81 Adds the signed #R$9D7F to the current value at IX+StatOffset+1, clamping to the maximum at IX+StatOffset (also if the add overflows 255) or to 0.
R $9D81 IX Unit record
@ $9D81 label=AdjustUnitStat
@ $9D9E label=AdjustStatClampToMax
@ $9DA6 label=AdjustStatSubtract

# ---------------------------------------------------------------------------
# Deployment
# ---------------------------------------------------------------------------
c $9E63 Deploy the units arriving this round
D $9E63 For every unit of the current team whose arrival round (+$1D) equals the round counter #R$77B5: up to 255 times pick a random cell row = +$1E + RND(+$25), column = +$1F + RND(+$26) (RND(n) is 0..n-1). The first cell that is not a unit and that the unit's movement type (+$05) may enter (map-cell stats byte not $FF) gets the unit; the cell's old contents are kept in +$14. If all 255 tries fail the routine gives up on this and all later units.
@ $9E63 label=DeployArrivingUnits
@ $9E6A label=DeployUnitLoop
C $9E71 Team
C $9E78 Not this team's unit
C $9E7A Arrival round
C $9E81 Not arriving this round
C $9E83 Up to 255 attempts
@ $9E85 label=TryDeploymentCell
C $9E86 Row = origin row + RND(row range)
C $9E95 Column = origin column + RND(column range)
C $9EA8 HL=map cell address
C $9EAF Remember the cell under the unit
C $9EB2 Occupied by a unit?
C $9EB6 Map cell stats for this element
C $9EBB +$05 = movement type: index of the AP cost byte
C $9EC3 $FF: this unit can't stand here
C $9ECB Put the unit on the map
@ $9ECF label=DeployNextUnit
@ $9ED7 label=DeploymentCellUnusable

# ---------------------------------------------------------------------------
# Opportunity fire
# ---------------------------------------------------------------------------
b $A082 Opportunity fire buffer pointer
D $A082 Next free (row, column, unit) entry in #R$B414.
@ $A082 label=OpportunityFireBufferPointer
W $A082,2

b $A084 Opportunity fire cells left
D $A084 Set to 166 at the start of the Raiders' turn; one is used per watched cell.
@ $A084 label=OpportunityFireCellsLeft

b $A085 Opportunity fire target cell
@ $A085 label=OpportunityFireTargetRow
@ $A086 label=OpportunityFireTargetColumn

c $A087 Get the map cell under the fire mode cursor
D $A087 Converts the view-relative pixel cursor into map row (#R$A085) and column (#R$A086).
@ $A087 label=GetFireCursorMapCell

c $A0AC Declare opportunity fire
D $A0AC Called when U is pressed in fire mode. Marks the unit as on opportunity fire (bit 7 of +$27, which also stops it being selected again this turn) and traces a line of map cells from the unit to the cursor cell using the fire-line stepping code (2 per straight step, 3 per diagonal, so the line stops at the cursor). Each cell is appended to #R$B414 as (row, column, unit). No AP are spent now: the unit keeps its remaining AP for the enemy's turn.
D $A0AC If the 166-cell allowance (#R$A084) runs out, NO MORE OPPORTUNITY FIRE AVAILABLE is shown.
@ $A0AC label=DeclareOpportunityFire
C $A0AC Any cells left this turn?
C $A0C2 Unit is on opportunity fire
C $A0C9 Firing unit's map cell
C $A0E6 Cursor's map cell is the target
C $A0F2 Set up the line, in map cells not pixels
C $A0F5 Range = 2*longest+shortest: exactly reaches the target
@ $A101 label=DeclareOpportunityFireLoop
C $A104 NC: step both axes (diagonal)
C $A106 Straight step along the longest axis
C $A11A Straight step costs 2
@ $A124 label=OpportunityFireDiagonalStep
C $A124 Diagonal step costs 3
C $A12D Move one row first...
C $A137 ...and record that intermediate cell too (Z: no cells left)
C $A13C Then one column
@ $A146 label=OpportunityFireRecordCell
C $A14B Reached the target?
@ $A154 label=NoMoreOpportunityFire
C $A162 NO MORE OPPORTUNITY FIRE AVAILABLE
@ $A17B label=AddOpportunityFireCell
C $A17B Append (row, column, unit) to the buffer
C $A190 One fewer cell left (Z when none)

b $A195 Saved state during opportunity fire
@ $A195 label=OpportunityFireSavedUnit
@ $A196 label=OpportunityFireSavedUnitStats
@ $A198 label=OpportunityFireSavedUnitXY
@ $A19A label=OpportunityFireSavedViewStart
@ $A19C label=OpportunityFireSavedCursor

c $A19E Check for opportunity fire at a moving unit
D $A19E Called from the computer's movement code (#R$677F) each time an Operative moves. For every other team (in practice the Raiders, who alone have a buffer) each watched cell in its buffer that matches the mover's cell triggers #R$A215 for the watching unit. Only the human side can use opportunity fire.
@ $A19E label=CheckOpportunityFire
C $A1BF For each team...
@ $A1C8 label=CheckOpportunityFireTeam
C $A1D0 ...except the one moving
C $A1D7 Its buffer: $B220+$1F4*(team+1)
C $A1E0 Up to 166 entries
C $A1E7 $FF: end of the entries
C $A1EC Row matches the mover?
C $A1F4 Column matches?
C $A1FA Yes: the watcher shoots
@ $A20A label=CheckOpportunityFireNextTeam

c $A215 Opportunity fire snap shot
D $A215 The watching unit fires a snap shot at the moving unit if it is alive (constitution +$09 not 0), has ammo (+$01 not 0) and has at least the snap shot cost INT(APmax*8/weapon+$07) AP left. If it can't afford the shot its AP are set to 0. The selected unit, view and cursor are saved and restored around the shot.
@ $A215 label=OpportunityFireShot
C $A21A The watching unit
C $A225 Dead?
C $A22B No ammo?
C $A243 C=snap shot cost
C $A24C Enough AP left?
@ $A252 label=OpportunityFireCantShoot
C $A252 No: lose all remaining AP
@ $A268 label=OpportunityFireFindMover
C $A268 Find the moving unit's cell on the map
C $A2A4 Aim the fire cursor at it
C $A2D0 Fire a snap shot
C $A2D3 Restore the moving unit, view and cursor

b $B414 Raiders' opportunity fire buffer
D $B414 Up to 166 entries of (row, column, watching unit), filled with $FF at the start of the Raiders' turn. Addressed as $B220+$1F4*(team+1) for team 0.
@ $B414 label=OpportunityFireBuffer
