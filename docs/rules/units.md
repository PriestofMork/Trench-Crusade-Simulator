# Units, items and abilities

Real unit and item entries are official game material. They live in
`data/private/` (gitignored) and never in the public repo. The public `data/`
folders hold only invented examples. This file describes the shape of the data,
not real entries.

## Unit entry

| Field | Meaning |
|---|---|
| Name | |
| Base size | in mm |
| Movement | inches, plus a movement type (for example infantry) |
| Ranged, Melee | dice modifiers |
| Armour | the unit's own Armour, before items |
| Hands | melee hands and ranged hands, both 2 unless stated |
| Keywords | faction (for example NEW ANTIOCH, PILGRIM), rank (ELITE, TROOPER) and model keywords (REGENERATE (1), ...) |
| Abilities | named abilities, each with its own rule |
| Equipment rules | which items it may take: everything, or lists of allowed or refused items per category |
| Pre-equipped wargear | items it always comes with |
| Ducat cost, limit, restrictions | for the warband builder later |

## Items

- Each item has a category (ranged weapon, grenade, melee weapon, armour, shield,
  equipment); a weapon may have more than one weapon category (for example melee
  and ranged), and is then used as each and takes its hands in each. It has hands, its numbers and keywords, and for the builder later a ducat
  cost and restrictions (for example "ELITE only").
- **Armour:** adds to the model's Armour (body armour 1 or 2). A model wears at most
  one armour item.
- **Shields:** add to Armour too, and can be combined with one armour item. A shield
  has HELD (one melee and one ranged hand).
- The model's Armour is its unit Armour plus its armour item plus its shield, then
  keywords such as ARMOUR PIERCING apply, capped at 3 (`attacks.md`).

## Abilities

Each ability is its own small rule, of any kind: an aura that is always on, an
action with its own success roll, a modifier on certain rolls, a reaction to some
event. They are implemented one by one, on the same registry as keywords.
