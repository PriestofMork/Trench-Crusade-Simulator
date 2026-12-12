# 024: Heretic Legion

## Goal

Heretic Legion is the second playable faction: imported, built in the warband
builder, and playing fully by its rules against New Antioch, locally and online.

Read `CLAUDE.md`, `docs/design.md`, "Keep testing lean" in `docs/tasks/README.md`,
`docs/rules/heretic-legion.md` (new: the rules for this brief, in our own words),
`docs/rules/warband-building.md` and brief 023 with its hand-over note. Brief
023's way of doing abilities, keywords, builder upgrades and pending decisions is
the pattern to follow.

## Starting point

A trial import was run by the planning thread and then deleted:
```
-s tools/import_snapshot.gd -- --snapshot=<the user's Compendium snapshot data folder> --faction=fc_hereticlegion
```
The snapshot is at `C:/Users/nikla/Desktop/Trench Crusade Compendium/trenchcompaniondatasnapshot-main/data`.

**What it found:**
- 8 units: Heretic Priest, Death Commando, Heretic Chorister, Heretic Trooper,
  Anointed Heavy Infantry, War Wolf Assault Beast, Artillery Witch, Wretched.
- 44 items.
- 21 abilities and 2 keywords not implemented.
- 5 item properties with no mapping: `cleave_mod`, `choose_bonus_ability`,
  `equipment_add_to`, `ammunition_keyword_add`, `ignore_mod elevated_position`.
- An error per unit: unknown tag `HERETIC`.

## Rulings

1. **Follow `docs/rules/heretic-legion.md`.** Its "(ruling)" lines are decisions.
   Anything it doesn't answer: stop and report, don't guess.
2. **Import:**
   - Add the HERETIC tag.
   - Map the five unmapped properties. Map `choose_bonus_ability` to Evil Power
     as the rules file describes, and `ignore_mod` to the three ignored
     modifiers.
   - Make the importer write factions side by side: shared item files written by
     both imports must come out identical.
   - Re-run the New Antioch import afterwards and check nothing in its output
     changed except intended fixes.
3. **Abilities and keywords:**
   - All of them, each its own small class on the existing registries, as in
     023, apart from Chattel (campaign).
   - **Removing models from the game:** Law of Hell's removal is a new kind of
     removal, not Out of Action. Make it an event the morale count and VP sources
     handle.
   - **Puppet Master:** the D6" straight-line move uses the existing movement
     engine for climbing, jumping and falling along the line.
     - The UI shows the line and the furthest reach before the player commits.
     - The player can then pick a shorter end point on the line.
   - **Mighty Explosion:** the blow-back runs through the same movement engine
     (stopping and falling). It is shown in the dice tray and the event log.
   - **Hide:** a state on the model, shown on it and on its card. Target pickers
     refuse a hidden model and give the reason.
4. **Warband builder:**
   - Heretic Legion as a faction choice.
   - The Legionnaire upgrade, with its limit and the Ranged-or-Melee choice.
   - Artillery Witch Battery: the 1,000-ducat rule, counted without the Witches.
   - Incendiary Ammunition assigned to a weapon.
   - The War Wolf's built-in weapons as pre-equipped.
5. **Matches:**
   - New Antioch against Heretic Legion works locally and online.
   - A built Heretic warband round-trips through the start screen pickers.
6. **Figures:** there are no Heretic models yet. Heretic units draw as the plain
   base cylinder, with no errors.
7. **Online and saves:** every new decision is a command, and the state hash
   covers new state: hidden, Talisman used, Legionnaire choice, removed models.

## Tests (lean)

One short test each, with small invented public data:
- Puppet Master: moves a model up to D6" in a straight line, and the line stops
  at impassable terrain.
- Hide: refuses targeting, and ends when an enemy comes within 1.5".
- Unholy Hymns: −1 die within 8", not stacking.
- Legionnaire: the limit, and the +1 to the chosen stat.
- Assault Beast: the double attack with the off-hand −1, and RISKY ending the
  activation.
- Infernal Strike: DEADLY on the target only.
- Mighty Explosion: D3" away from the right point, and stops at a wall.
- Law of Hell: removes the Wretched and leaves it out of morale.
- Dark Blessing: the marker goes to the nearest ELITE HERETIC.
- Silent, Talisman, Fiery Exodus, Evil Power and Harrowing Assault: one each.
- The importer: two factions sharing an item give identical item files.

## Done when

- The test command in `CLAUDE.md` passes with public data only.
- The Heretic Legion import report lists nothing as not implemented apart from
  campaign-only rules, and has no errors and no unmapped properties.
- With the private data, you have built a legal 700-ducat Heretic Legion warband
  and played a short local match against a New Antioch warband. Use at least
  Puppet Master, Hide, a War Wolf double attack and an Infernal Bomb.
- The report (under about 40 lines) lists any rule the rules file left open,
  and ends with a "How to test by hand" list.

## Out of scope

- Heretic variants and their rules, mercenaries, exploration items, campaign
  rules (Chattel, roster removal).
- Difficult terrain.
- Heretic figures.
