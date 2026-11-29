# Combat: chance to hit, scatter, fire line, damage, melee.  See Docs/combat.md.
# Formulas here are checked against the original code by tools/test_rules.py.

D $7A48 Uniform random number in [0, RandomNumberMax). Mixes the R register, a ROM byte at $06xx (indexed by R), a rolling 32-byte seed table and FRAMES, then rejection-samples (up to 255 tries) below RandomNumberMax; if every try fails it returns RandomNumberMax/2. A port can use any uniform RNG.
R $7A48 O:A Random number

D $7A7A Max damage for weapon/attack type A (row) against target class B (column): WeaponTypeVsUnitTypeMaxDamageTable[8*A+B]. Column 0=human, 1=droid (unit +$0E), 2=scenery (map cell +$03). Ranged rows come from weapon +$0C, melee rows from weapon +$0B (0=weapon butt, 1=light sabre) or unit +$0F when unarmed.
R $7A7A A Row (attack type)
R $7A7A B Column (target class)
R $7A7A O:A Maximum damage

D $7A8A C = (A*8) div B, truncated. Used for action point costs (APmax*8/divisor) and for morale loss. Never returns if B is 0.

D $7AA2 Apply a hit to unit UnitHitByShot. Damage = rand(A+1) + rand(A+1); minus the target's armour (+$0D); minus the protection (+$07) of the map cell the target stands on; clamped to remaining constitution (+$09). A surviving target loses 16 morale per whole eighth of its maximum constitution lost. A killed target is replaced on the map by the cell it stood on, drops its objects, and the killer's team scores the victim's points value (+$02): the killer gains that much morale and every unit gains points/4 morale, or loses points/4 if it is on the victim's team.
R $7AA2 A Maximum damage (from #R$7A7A, less any range reduction)
@ $7BDC label=VictimsTeamLosesMorale
C $7BCA Same team as the victim? Then this unit loses morale (not "friendly fire")
N $7BB2 Every unit (200-254): +points/4 morale, or -points/4 if on the victim's team.

D $7D92 Bresenham step: accumulator += shortest; if accumulator >= longest then subtract longest and step both axes (NC), else step the longest axis only (C).
C $7DA4 Carry: accumulator < longest, so advance on the longest axis only
C $7DA8 No carry: accumulator wrapped, so advance on both axes (diagonal)

D $7E55 Draw the fire line pixel by pixel from the firer's cell centre towards (and beyond) the target point until a pixel already set in the fire-mode view is touched (a hit), the weapon's range is used up (2 bullet AP per orthogonal pixel, 3 per diagonal; range = weapon +$02 * 16), or the map edge is reached. The view scrolls when the line leaves it. Line of fire is therefore pixel-exact against the fire-mode graphics (#R$D5F0).

D $813F Show the fire mode menu and compute: chance to hit = weapon +$03 + skill * weapon +$04; aimed shot AP = APmax*8/(weapon +$06); snap shot AP = APmax*8/(weapon +$07).

D $81E9 Scatter one axis of an off-target shot. D = 65 + rand(85 + P + P/2) (8-bit!); offset = (MultipleOfLengthOfFireLine/8) div D, plus 1 if the remainder is less than D/2; added or subtracted on a coin toss. BUG: with P >= 71 the 8-bit sum can wrap: rand=191 makes D=0 and the division loop at #R$820F never ends (the game hangs); rand=192..232 makes D tiny and the shot flies wildly. Only an aimed Blast Torch shot (85%) reaches P >= 71, so roughly 1 missed aimed Blast Torch shot in 106 hangs the game.
R $81E9 O:HL Axis coordinate with random offset
C $81F9 8-bit add: wraps to 0..41 when rand >= 191 (see BUG above)
C $821F Remainder >= D/2: no adjustment (note: rounds UP when the remainder is small)

D $975A Melee setup. With a weapon in use (weapon +$00 bit 0): chance = weapon +$03 + weapon skill, returns A = weapon +$0B (damage row), B = weapon +$0D (AP divisor). Unarmed: chance = 20 + 2*skill, A = unit +$0F, B = 40.
R $975A O:A Damage table row for the attack
R $975A O:B AP divisor (cost = APmax*8/B)

N $9797 Melee attack on an enemy unit (movement result 0): costs APmax*8/B AP (also added to +$22), hits if rand(100) < ChanceToHitPlusWeaponSkill, damage via #R$7AA2.
N $9832 Movement blocked by scenery (result 1): melee attack on it if destructible (map cell +$04 < 255). Costs APmax*8/B AP; destroyed (replaced by floor) if rand(max+1)+rand(max+1) >= strength (+$04); the attacker gains map cell +$05 morale. (The team score was meant to rise by the same amount, but A is overwritten with the team number at $9894 - see Docs/combat.md.)

D $99A2 Aimed shot: costs ActionPointsForAimedShot; uses the full PercentageChanceToHit.
D $99B4 Snap shot: costs ActionPointsForSnapShot; PercentageChanceToHit is halved.
N $9A6B Roll rand(100): below PercentageChanceToHit is ON TARGET (fire straight at the cursor); otherwise the miss margin m = roll-P+1 scatters the target point on each axis (see #R$81E9) with MultipleOfLengthOfFireLine = (m/2+1) * (2*max(|dx|,|dy|) + min(|dx|,|dy|)).
N $9B3F Range falloff: max damage is reduced by bullet AP spent div (8 * weapon +$01). Weapon +$01 is 255 (no falloff) for every weapon except the AUTO-RIFLE (6): -1 per 48 bullet AP, i.e. per 24 orthogonal or 16 diagonal pixels.
N $9B6C A scenery element (< 146) was hit: max = table[weapon +$0C][cell +$03] - falloff; destroyed if rand(max)+rand(max) >= strength (+$04), then the firer gains cell +$05 morale. (The team score was meant to rise too, but A is overwritten with the team number at $9BB4.)
C $9BF5 Action points for the shot are only taken now (TrySpend only checked them)
