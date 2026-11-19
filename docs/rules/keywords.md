# Keywords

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
| FIRE, GAS, SHRAPNEL | After the injury roll, place one extra blood marker on the target, even if the injury roll itself placed none. Nothing if the target went Out of Action. |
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

- Each model has a number of melee hands and of ranged hands, both 2 unless its
  profile says otherwise. A one-handed weapon takes one hand of its kind, a
  two-handed weapon two. Grenades need no hand. A HELD item takes one of each.

## Charge bonus

- The D6 added to a charge's distance is the charge bonus.

## Model keywords

| Keyword | Effect |
|---|---|
| BLESSED (X) | Starts the game with X blessing markers. |
| DEMONIC | Has NEGATE FIRE. |
| FEAR | Melee attacks against it get -1 die. A model with FEAR ignores FEAR on others. |
| FIRETEAM | Comes as a pair with another FIRETEAM model (warband building). |
| FLYING | Moves, retreats and charges through the air. It still cannot end on impassable terrain, still takes the risky roll for dangerous terrain, and makes no injury roll when it falls. |
| GOLEM | An Out of Action result counts as Down instead, unless it came from a Bloodbath. Its blood markers cannot be spent by its own player. Has NEGATE FEAR and NEGATE GAS, and cannot have TOUGH. |
| INFILTRATOR | Deploys after the other models, anywhere out of every enemy's line of sight and at least 8" from the closest enemy. |
| LEADER | +1 die on morale rolls while a LEADER is on the table and not Down or Out of Action. |
| NEGATE (X) | The model ignores keyword X (for example FIRE, GAS, FEAR, HEAVY or CUMBERSOME). |
| REGENERATE (X) | At the start of its activation, before its actions, it may remove up to X blood markers. |
| SKIRMISHER | When targeted by a charge while not within 1" of an enemy, it may move up to D3". It must end more than 1" from every enemy. If another model is then in the way, the charger must charge that model instead. |
| STRONG | Has NEGATE HEAVY. May use one two-handed melee weapon as a one-handed one, unless it is CUMBERSOME. |
| TOUGH | Its first Out of Action result counts as Down instead. |

## Open questions

1. GOLEM: "its blood markers cannot be spent by its own player" — can a player
   ever spend blood markers on their own model? In our rules only the opponent
   spends blood markers, so this would have no effect. What is meant?
2. NEGATE CUMBERSOME on a model: the model may then carry a CUMBERSOME weapon in
   one hand if it is STRONG?
3. TOUGH with GOLEM excluded; does TOUGH's Down also apply to a Bloodbath result?
   (Assumed yes: its first Out of Action of any kind becomes Down.)
4. SKIRMISHER: is the D3" move a free move with the normal movement rules (no
   rolls), made before the charge D6 is rolled?
5. Dangerous terrain does not exist yet; FLYING's risky roll waits for it.
