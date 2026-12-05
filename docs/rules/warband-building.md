# Warband building

How a warband is put together before a match. Costs, limits and restrictions
come from the faction data (`data/private/factions/`, from the Trench Companion
import). This file covers only the rules around that data.

- **Budget:** a warband has a ducat budget and a glory budget, chosen when it is
  made. The standard game is 700 ducats and 0 glory. Everything bought in ducats
  together may not cost more than the ducat budget, and the same goes for glory.
- **What it costs:** each model costs its unit's cost plus the items bought for
  it. An item's cost can differ per unit (the unit's `item_costs`). Pre-equipped
  items cost nothing.
- **Roster limits:** each unit appears at least `min` and at most `max` times.
  A `min` of 1 means the warband cannot be played without that unit (for New
  Antioch, the Lieutenant).
- **Item limits and restrictions:** as the faction data says. Examples are a
  limit per warband, "ELITE only", or "needs an item with a given keyword". The
  unit's own equipment rules apply as well (`units.md`).
- **Armour and shields:** at most one armour item and one shield per model
  (`units.md`).
- **Not yet covered** (later briefs): unit upgrades such as the Yeoman's Trench
  Mole, Fireteam pairs, mercenaries, exploration items and the campaign.
