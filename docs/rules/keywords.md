# Weapon keywords

In the project owner's words, lightly edited. Each keyword is a modifier provider,
reaction or action setting in `core/`, never a special case in the roll resolver.

| Keyword | Effect |
|---|---|
| ARMOUR PIERCING | The target's Armour counts as 1 lower. |
| ASSAULT | The model can shoot and still charge or fight in the same activation. |
| AUTOMATIC (X) | The Shoot action makes X ranged attacks, one after another. After the first, each further attack may switch to a target within 6" of the last target attacked. |
| BLAST (X) | Hits every model within X" of the targeted point that the point can see. The attacker may also target a point on the ground instead of a model. |
| BLOCK | Attackers that charged this model this activation get -1 die. |
| CLEAVE (X) | Makes X melee attacks. |
| CRITICAL | A critical gives +2 injury dice instead of +1. |
| CUMBERSOME | Always needs two hands. |
| DEADLY | The injury roll uses 3d6. |
| FIRE, GAS, SHRAPNEL | After the injury roll, place one extra blood marker on the target. |
| FLAMETHROWER | Always hits (no attack roll) and cannot crit. |
| HEAVY | Only one per model. No charge bonus. The model cannot shoot after moving. |
| IGNORE ARMOUR | The target's Armour is ignored. |
| PISTOL | Works as a melee and a ranged weapon. In melee, the attack may use the Melee or the Ranged characteristic. |
| RELOAD | The activation ends after the attack. |
| RISKY | A failed attack roll ends the activation. |
| SCATTER | On a missed attack, the enemy may move the target point by as many inches as the roll fell short of 7 (a 4 moves it 3"). |
| SHOTGUN | At long range, -1 injury die instead of -1 die on the attack roll. |

## Hands

- A model has two hands. A one-handed melee weapon takes one, a two-handed weapon
  takes two. Grenades need no free hand.
- A model with the STRONG ability may carry one two-handed weapon in one hand
  (except CUMBERSOME weapons).

## Open questions

1. **Charge bonus:** HEAVY mentions a charge bonus. What does a charging model get?
   (Proposal: +1 die on its melee attacks in the activation it charged.)
2. **Shooting and fighting in one activation:** ASSAULT implies the base rule is
   that a model that shoots cannot charge or fight in the same activation. Does it
   also work the other way (charge or fight, then no shooting)?
3. **HEAVY "after moving":** does that mean any move action in this activation,
   including Dash? Does standing up count?
4. **BLAST:** one attack roll, then an injury roll against every model hit?
   Friendly models within X" are hit too? On a ground point, what is the attack roll
   made with (no cover, no target)?
5. **SCATTER:** after the point is moved, does the blast still hit everything
   around the new point?
6. **FLAMETHROWER:** does it still need a target in line of sight and range like any
   ranged attack, and is it one target or an area?
7. **DEADLY with Bloodbath:** they do not stack (both make it 3d6)?
8. **PISTOL:** may a model in melee shoot it at an enemy it is in melee with, as a
   ranged attack? Does it count as one of the equipped melee weapons for the Fight
   action, using a hand?
9. **Shields:** does a shield take a hand?
10. **AUTOMATIC chain:** does each attack in the chain also need its target in line
    of sight and range, and may it go back to an earlier target?
