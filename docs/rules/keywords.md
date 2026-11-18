# Weapon keywords

In the project owner's words, lightly edited. Each keyword is a modifier provider,
reaction or action setting in `core/`, never a special case in the roll resolver.

| Keyword | Effect |
|---|---|
| ARMOUR PIERCING | The target's Armour counts as 1 lower. |
| ASSAULT | The model can shoot and still charge or fight in the same activation. |
| AUTOMATIC (X) | The Shoot action makes X ranged attacks, one after another. After the first, each further attack may switch to a target within 6" of the last target attacked, including an earlier one. Every attack needs its own line of sight and range. |
| BLAST (X) | The attack targets a point: either a point on the ground, or a model, in which case the point is the centre of its base. Roll to hit against that point. On a hit, every model within X" of the point that the point can see is hit, friendly ones too, and each gets its own injury roll. |
| BLOCK | Attackers that charged this model this activation get -1 die. |
| CLEAVE (X) | Makes X melee attacks. |
| CRITICAL | A critical gives +2 injury dice instead of +1. |
| CUMBERSOME | Always needs two hands. |
| DEADLY | One extra base die on the injury roll (3d6; 4d6 with a Bloodbath). |
| FIRE, GAS, SHRAPNEL | After the injury roll, place one extra blood marker on the target. |
| FLAMETHROWER | The attack needs a target in line of sight and range as usual, but makes no attack roll: it hits automatically, so it can never crit. |
| HEAVY | Only one per model. No charge bonus: the model charges with its Movement only, without the D6. In one activation the model can either take move actions or shoot with this weapon, not both. Standing up is not moving. |
| IGNORE ARMOUR | The target's Armour is ignored. |
| PISTOL | Works as a melee and a ranged weapon. It counts as an equipped melee weapon and takes a hand. A model in melee may shoot it at an enemy it is in melee with. In melee, the attack may use the Melee or the Ranged characteristic. |
| RELOAD | The activation ends after the attack. |
| RISKY | A failed attack roll ends the activation. |
| SCATTER | On a missed attack, the enemy may move the target point by as many inches as the roll fell short of 7 (a 4 moves it 3"). The blast then hits around the new point. |
| HELD | The item always takes one melee hand and one ranged hand (shields). |
| SHOTGUN | At long range, -1 injury die instead of -1 die on the attack roll. |

## Hands

- A model has two hands for melee weapons and, separately, two hands for ranged
  weapons. A one-handed weapon takes one hand of its kind, a two-handed weapon two.
  Grenades need no hand. A HELD item takes one of each.
- A model with the STRONG ability may carry one two-handed melee weapon in one hand
  (not a CUMBERSOME weapon).

## Charge bonus

- The D6 added to a charge's distance is the charge bonus.

## Open questions

1. Hands: is it right that melee and ranged hands are counted separately (two of
   each)? (Assumed, from HELD taking one of each.)
