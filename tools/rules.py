"""Reference implementation of Rebelstar's combat arithmetic.

Each function mirrors one routine of the original code bit-for-bit (8/16-bit
wrap-around included) and names it, so a port can be checked against it.
tools/test_rules.py runs these against the real routines in a Z80 simulator.

`rand(n)` stands for GetRandomNumberIn_A ($7A48) with RandomNumberMax=n: a
uniform integer in [0, n).  Functions that consume random numbers take them
as arguments, in the order the original code draws them.
"""


def div8(a, b):
    """$7A8A: C = (A*8) // B   (truncates; never returns if B == 0)."""
    if b == 0:
        raise ZeroDivisionError('original code loops forever')
    return ((a * 8) // b) & 0xFF


def div_round(a, b):
    """$8F04: A/B rounded to nearest, halves rounded up: q + (r >= (B+1)//2)."""
    q, r = divmod(a, b)
    return (q + (1 if r >= (b + 1) // 2 else 0)) & 0xFF


def damage_max(table, weapon_type, target_type):
    """$7A7A: WeaponTypeVsUnitTypeMaxDamageTable[$B14C + 8*type + column]."""
    return table[8 * weapon_type + target_type]


# ---- firing ------------------------------------------------------------------

def chance_to_hit(base, per_skill, skill):
    """$813F: %Chance OnTarget for a ranged weapon (aimed shot)."""
    return (base + skill * per_skill) & 0xFF


def snap_chance(p):
    """$99C4: a snap shot halves the chance (rounding down)."""
    return p >> 1


def shot_ap_cost(ap_max, divisor):
    """$8198/$81B2: aimed cost uses weapon +6, snap cost weapon +7."""
    return div8(ap_max, divisor)


def miss_margin(roll, p):
    """$9A7A: roll in [0,100) >= p  ->  margin in [1, 100-p]."""
    return (roll - p + 1) & 0xFF


def fire_line_length(dx, dy):
    """$9ABB: 2*max + min of |dx|,|dy| (pixels) - a cheap distance measure."""
    dx, dy = abs(dx), abs(dy)
    return (2 * max(dx, dy) + min(dx, dy)) & 0xFFFF


def scatter_multiple(margin, length):
    """$9AE1: (margin//2 + 1) * length, 16-bit."""
    return (((margin >> 1) + 1) * length) & 0xFFFF


def scatter_range(p):
    """$81E9: RandomNumberMax for the scatter divisor, 8-bit."""
    return (0x55 + p + (p >> 1)) & 0xFF


def scatter_axis(p, multiple, axis, rand_divisor, rand_coin):
    """$81E9 OffsetAxisRandomlyInto_HL.

    rand_divisor = rand(scatter_range(p)); rand_coin = rand(100).
    Returns the new axis coordinate (16-bit), or raises if the original hangs.

    Quirks reproduced: the divisor is 8-bit ((rand+65) & 255), so it can wrap
    to 0 (=> the original loops forever) or to a tiny value; and the quotient
    is rounded UP when the remainder is *less* than half the divisor.
    """
    d = (rand_divisor + 0x41) & 0xFF
    if d == 0:
        raise RuntimeError('original code hangs (divisor wrapped to 0)')
    h = multiple >> 3
    q, r = divmod(h, d)
    if r < (d >> 1):
        q += 1
    q &= 0xFF
    return (axis + q) & 0xFFFF if rand_coin >= 50 else (axis - q) & 0xFFFF


def range_damage_reduction(pixel_ap_spent, falloff):
    """$9B3F: max damage lost to range = spent // (8*falloff), falloff=weapon +1.

    Bullet AP: 2 per orthogonal pixel step, 3 per diagonal step."""
    return min(pixel_ap_spent // (8 * falloff), 255) if falloff else 0


# ---- damage to units -----------------------------------------------------------

def unit_damage(max_damage, roll1, roll2, armour, protection, constitution):
    """$7AA2 ApplyWeaponDamageToHitUnit_A, damage part.

    roll1, roll2 = rand(max_damage+1).  Returns damage actually done (0 if
    absorbed), clamped to the target's remaining constitution."""
    if max_damage == 0:
        return 0
    dmg = (roll1 + roll2) & 0xFF
    dmg -= armour
    if dmg <= 0:
        return 0
    dmg -= protection
    if dmg <= 0:
        return 0
    return min(dmg, constitution)


def morale_loss(damage, constitution_max, morale):
    """$7AFB: 16 morale per 1/8 of max constitution lost (floor), clamped."""
    loss = ((div8(damage, constitution_max)) << 4) & 0xFF
    return min(loss, morale)


def melee_chance(weapon_base=None, skill=0):
    """$975A: with a weapon: weapon base% + skill; unarmed: 20 + 2*skill."""
    if weapon_base is None:
        return (20 + 2 * skill) & 0xFF
    return (weapon_base + skill) & 0xFF


def scenery_destroyed(roll1, roll2, strength):
    """$9B86/$9883: two damage rolls summed; destroyed if sum >= strength."""
    return ((roll1 + roll2) & 0xFF) >= strength
