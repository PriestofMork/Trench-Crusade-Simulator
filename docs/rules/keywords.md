# Keywords

In the project owner's words, lightly edited. Each keyword is a modifier provider,
reaction or action setting in `core/`, never a special case in the roll resolver.

| Keyword | Effect |
|---|---|
| ARMOUR PIERCING | The target's Armour counts as 1 lower. |
| ASSAULT | The model can shoot and still charge or fight in the same activation. |
| AUTOMATIC (X) | Ranged attacks only (in melee a weapon makes one attack). The Shoot action makes X ranged attacks, one after another. The targets may differ, as long as all targets of one Shoot action are within 6" of each other (earlier targets included). Every attack needs its own line of sight and range. |
| BLAST (X) | The attack targets a point: either a point on the ground, or a model, in which case the point is the centre of its base. Roll to hit against that point. On a hit, every model within X" of the point that the point can see is hit, friendly ones too, plus friendly models within 1" of a hit enemy; each gets its own injury roll. Only the chosen target gets the extra critical injury die. If the target model is in melee, every model in that melee is hit too, each model once (see "Shooting into melee" in `attacks.md`); no shooting-into-melee d6 is rolled. |
| BLOCK | Attackers that charged this model this activation get -1 die. |
| CLEAVE (X) | Makes X melee attacks. |
| CRITICAL | A critical gives +2 injury dice instead of +1. |
| CUMBERSOME | Always needs two hands. |
| DEADLY | One extra base die on the injury roll (3d6; 4d6 with a Bloodbath). |
| FIRE, GAS, SHRAPNEL | After the injury roll, place one extra blood marker on the target, even if the injury roll itself placed none. Nothing if the target went Out of Action. Each of these keywords adds its own marker: a weapon with FIRE and GAS adds two. |
| FLAMETHROWER | The attack needs a target in line of sight and range as usual, but makes no attack roll: it hits automatically, so it can never crit. |
| HEAVY | Only one per model. No charge bonus: the model charges with its Movement only, without the D6. In one activation the model can either move or shoot with this weapon, not both. Moving means any move action and Dash; standing up is not moving. |
| IGNORE ARMOUR | The target's Armour is ignored. |
| PISTOL | Works as a melee and a ranged weapon. It counts as an equipped melee weapon and takes a hand. A model in melee may shoot it at an enemy it is in melee with. In melee, the attack may use the Melee or the Ranged characteristic. |
| RELOAD | The activation ends after the attack. |
| RISKY | A failed attack roll ends the activation. |
| SCATTER | On a failed attack roll, the opponent moves the target point exactly as many inches as the roll fell short of 7 (a 4 moves it 3"), in a direction of their choice, to a point on the battlefield, on a terrain piece or on a model's base. The new point must have line of sight to the original target point; if no such point exists, the attack misses. The blast then hits around the new point, with no new roll and no critical die. |
| HELD | The item always takes one melee hand and one ranged hand (shields). With two hands of each, the model can then only also use a one-handed weapon of each kind. |
| IGNORE LONG RANGE | The long range penalty does not apply to this weapon. |
| FUMBLE | If the attack roll totals 2 (two 1s; success rolls have no flat modifiers, so nothing else gives 2), the attack lands at the attacker's feet: it is resolved as a hit against the attacker itself (for a BLAST weapon, the point is the centre of the attacker's base). No critical die. |
| GRENADE | Takes no hand, does not count as a weapon carried, can be used any number of times unless it has USES PER GAME (X), which limits it. A GRENADE with BLAST must target a model; it cannot target a point on the ground. |
| SHOTGUN | At long range, -1 injury die instead of -1 die on the attack roll. |
| +X / -X DICE | X plus or minus dice on the attack roll with this weapon. |
| +X / -X INJURY DICE | X plus or minus dice on the injury roll of a hit with this weapon. |
| +X INJURY MODIFIER | X is added to the total of the injury roll of a hit with this weapon, after the dice are added up (as Armour is subtracted). |
| IGNORE COVER | The cover modifier does not apply to attacks with this weapon. |
| SHIELD COMBO | Beside this two-handed weapon, a shield takes no hand of the weapon's kind. |
| BAYONET LUG | A bayonet may only be taken together with a ranged weapon that has this keyword. |
| CONSUMABLE | Campaign only (the item is lost after the game it is used in); no effect in a single game. |

## Hands

- Each model has a number of melee hands and of ranged hands, both 2 unless its
  profile says otherwise. A one-handed weapon takes one hand of its kind, a
  two-handed weapon two. Grenades need no hand. A HELD item takes one of each.

## Charge bonus

- The D6 added to a charge's distance is the charge bonus.

## Sources

- Where the published rules (the Trench Companion data) and these files differ, the
  published rules win unless the project owner has stated a house rule here.
- The Synod of Strategic Prophecy files are homebrew and are not a source.

## Keywords are listed, never implied

Items and units carry exactly the keywords written on them. A keyword never adds
another keyword automatically (FUMBLE is common on grenades, but only grenades that
list it have it). The exceptions are keywords whose own rule text says "has X"
(DEMONIC, GOLEM, STRONG).

## Injury result names

- 1 or less: no effect. 2–6: a **minor hit** (one blood marker). 7–8: Down. 9+: Out
  of Action. "Down results become minor hits" (Steadfast) means a 7–8 result places
  only the one blood marker.
- Result conversions stack, model keywords first: an Out of Action that TOUGH or
  GOLEM turns into Down is then a minor hit for a model with Steadfast.

## Model keywords

| Keyword | Effect |
|---|---|
| BLESSED (X) | Starts the game with X blessing markers. |
| COVER | The model always counts as in cover (IGNORE COVER on the attacker's weapon still removes it). |
| DEMONIC | Has NEGATE FIRE. |
| FEAR | Melee attacks against it get -1 die. A model with FEAR ignores FEAR on others. |
| FIRETEAM | Comes as a pair with another FIRETEAM model (warband building). Not implemented yet. |
| FLYING | Not implemented yet. Moves, retreats and charges through the air. It still cannot end on impassable terrain, still takes the risky roll for dangerous terrain, and makes no injury roll when it falls. |
| GOLEM | An Out of Action result counts as Down instead, unless it came from a Bloodbath. Only an injury total of 9 or more on a Bloodbath takes it Out of Action. Its own player can never remove or heal its blood markers (REGENERATE or any other effect). Has NEGATE FEAR and NEGATE GAS. No model has both GOLEM and TOUGH; if one did, GOLEM would not apply. |
| INFILTRATOR | Deploys after the other models, anywhere out of every enemy's line of sight and at least 8" from the closest enemy. |
| LEADER | +1 die on morale rolls while a LEADER is on the table and not Down or Out of Action. |
| NEGATE (X) | The model ignores keyword X (for example FIRE, GAS, FEAR, HEAVY or CUMBERSOME). |
| REGENERATE (X) | At the start of its activation, before its actions, it removes up to X of its blood markers. Automatic, no choice. |
| SKIRMISHER | Only while not in melee: when it is declared as the target of a charge, before the charge D6 is rolled, its player rolls a D3 and may move it up to that many inches, following the normal movement rules (climbs, jumps and drops with their rolls). It must end more than 1" from every enemy. Then the charger rolls and charges as normal, towards the new position; if another model is now in the way, the charger must charge that model instead. |
| STRONG | Has NEGATE HEAVY. May use one two-handed melee weapon as a one-handed one, unless it is CUMBERSOME. |
| TOUGH | Its first Out of Action result, of any kind (Bloodbath included), counts as Down instead. Once per game. |

## Clarifications (confirmed)

- A SKIRMISHER reacts only when it is the declared charge target, not when it
  interposes. A Down SKIRMISHER does not move. If it goes Out of Action during its
  move, the charge fails without the D6.
- Blood markers spent one by one on a GOLEM never take it Out of Action; only a
  Bloodbath with a total of 9 or more does.
- STRONG gives NEGATE HEAVY only. Through it a STRONG model also ignores HEAVY's
  one-per-model limit; its hands still limit what it carries. A STRONG model still needs two hands for a
  CUMBERSOME weapon.
- A model with NEGATE CUMBERSOME treats a CUMBERSOME weapon as if it had no
  CUMBERSOME keyword (so with STRONG it could carry it in one hand).

## Open questions

1. Dangerous terrain does not exist yet; FLYING's risky roll waits for it.
