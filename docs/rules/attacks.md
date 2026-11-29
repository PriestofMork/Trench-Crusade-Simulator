# Attacks and injuries

"Within" is always measured edge to edge between the two models' cylinders, in 3D,
in a straight line, ignoring terrain.

## Shoot action

- One Shoot action per activation, with one ranged weapon or grenade.
- A model that shoots cannot charge or fight in the same activation, and a model
  that charged or fought cannot shoot, unless a keyword allows it (ASSAULT). It makes one
  ranged attack. Keywords can change this (see `keywords.md`), most often
  AUTOMATIC (X).
- Grenades are used as ranged attacks and do not need a free hand.
- A model in melee cannot shoot, unless a keyword allows it (PISTOL).
- A Down model can be targeted, with no extra modifier.

### Two Shoot actions

- Some weapons (submachine guns) give the model two separate Shoot actions with
  that weapon each activation: after the first, the Shoot action is available once
  more. This is a property of the weapon in the data.

## Ranged attack

- Requires line of sight (`line-of-sight.md`) and the target within weapon range.
- Make a success roll. On a success, make an injury roll against the target.

Dice modifiers:

| Source | Modifier |
|---|---|
| Ranged characteristic | as on profile |
| Long range: target is more than half the weapon's range away | -1 |
| Target in cover | -1 |
| Elevated position: attacker stands at least 3" higher than the ground the target stands on | +1 |
| Keywords, abilities, skills | as stated |

### Cover

- Every terrain piece at least 1/2" high can give cover.
- Each piece carries a cover width tag set by the map maker: the largest base it is
  wide enough to cover, 40 mm, 50 mm or 60 mm. A piece without the tag covers every
  base size. A model whose base is larger than the tag gets no cover from it.
- A target is in cover when all three hold:
  1. it is within 1" of a piece that can cover its base size;
  2. that piece is at least partly between the target and the attacker;
  3. the attacker cannot see the target's entire base.
- Models never give cover.

### Shooting into melee

- When the chosen target is in melee, roll a d6: on 1–3 the attack goes against one
  of the attacker's own models in that melee, on 4–6 against the chosen enemy.
- The new target must be a legal target (line of sight, range). If it is not, the
  attack misses.
- Then resolve a normal attack against that model, working out range, cover and
  other modifiers for it.
- A weapon with the BLAST keyword makes no d6 roll. If its attack roll hits the
  chosen model, every model in that melee is hit as well as the normal blast area
  (see BLAST in `keywords.md`); each model is hit once, even if it is in both. The
  melee is the target, every model within 1" of it, every model within 1" of those,
  and so on. A scatter or a fumble hits only around its new point.

## Fight action

- One Fight action per activation. It makes one melee attack with each melee weapon
  the model has equipped, in an order the player chooses, each against any enemy
  the model is in melee with.
- The first attack is the main-hand attack. Every further attack is an off-hand
  attack and gets -1 die.
- A two-handed weapon is always the main-hand attack, so it goes first.
- Free attacks against a retreating model: one melee attack with one melee weapon of
  the attacker's choice. Keywords that add attacks to that weapon (CLEAVE) apply.

## Melee attack

- The attacker must be in melee with the target (within 1").
- Make a success roll. On a success, make an injury roll against the target.

Dice modifiers:

| Source | Modifier |
|---|---|
| Melee characteristic | as on profile |
| Off-hand attack | -1 |
| Defended obstacle | -1 |
| Keywords, abilities, skills | as stated |

### Defended obstacle

- Works like cover, in melee: the target is within 1" of a piece that can cover its
  base size and that is at least partly between the two models. In practice: a
  sandbag between them.

## Injury roll

- Roll 2d6, with dice modifiers:

| Source | Modifier |
|---|---|
| The attack roll was a critical | +1 |
| Melee attack against a Down target | +1 |
| Fall of 3" or more (see `movement.md`) | +1 per full 3" |
| Blood markers spent by the attacker's player | +1 each |
| Blessing markers spent by the target's player | -1 each |
| Weapon keywords, abilities, skills | as stated |

- Then add up the dice, add any flat injury modifier (+X INJURY MODIFIER, see
  `keywords.md`), and subtract the target's Armour from the total. Armour
  (after keywords such as ARMOUR PIERCING) is at most 3.
- Result:

| Total | Result |
|---|---|
| 1 or less | No effect. |
| 2–6 | One blood marker on the target. |
| 7–8 | One blood marker, and the target goes Down. |
| 9+ | The target is Out of Action. |

- Every injury roll works the same way, whatever caused it (a weapon, a fall).
- A Down result on a model that is already Down places one extra blood marker on it.
- An Out of Action model is removed from the table. It no longer blocks sight or
  counts for anything except morale.

## Bloodbath

- The attacker's player may spend 6 blood markers against a standing target, or 3
  against a Down target, to add one base die to the injury roll (2d6 becomes 3d6).
- It stacks with DEADLY: both together make 4d6.
- All other modifiers apply as usual, keeping that many dice (see `rolls.md`).

## Clarifications (confirmed)

- Cover pieces are things like walls, sandbags, trench walls and scenery. A piece a
  model stands on is below it, so it never gives that model cover or a defended
  obstacle.
- A target exactly at a weapon's range is in range, and two models exactly 1" apart
  are in melee: "within" always includes the exact distance.
- There are no unarmed attacks: a model without a melee weapon cannot Fight and
  makes no free attack.

## Open questions

See the end of `keywords.md`.
