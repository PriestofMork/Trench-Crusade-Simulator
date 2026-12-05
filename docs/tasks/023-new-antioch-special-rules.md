# 023: New Antioch special rules

## Goal

Every New Antioch ability and keyword that the import report lists as not
implemented works in a match. With that, a warband built in the 022 builder plays
fully by its rules.

Read `CLAUDE.md`, `docs/design.md`, "Keep testing lean" in `docs/tasks/README.md`,
and `docs/rules/new-antioch.md` (new: the rules for this brief, in our own words).
Also read `docs/rules/turn-structure.md`, `markers.md`, `attacks.md`, `morale.md`,
`terrain.md` and `warband-building.md`.

Start from `data/private/import_report_fc_newantioch.txt` and the
`"not_implemented"` entries in `data/private/units/` and `data/private/items/`.

## Rulings

1. **Follow `docs/rules/new-antioch.md`.** Its "(ruling)" lines are decisions. If
   something it doesn't answer comes up, stop and report it; don't guess.
2. **Use the existing registries:** abilities, keywords, actions, roll modifier
   providers, pending decisions.
   - Each ability is its own small class.
   - When one is implemented, take it out of the unit's or item's
     `"not_implemented"` (or the importer's list), so the game no longer warns
     about it.
   - Rule text never goes into the public repo.
3. **Fireteams:**
   - Saved in the warband file as `"fireteams": [[i, j], ...]`, by model index.
   - Formed in the 022 builder by pairing models: the check allows up to 2, each
     model in at most one.
   - In a match:
     - both models show as one activation (a link drawn between them, both lit);
     - the action bar acts for whichever of the two is selected, and the player
       switches between them freely.
   - Joint activation, the Concentrated Attack spending option in the marker
     prompt, and the "partner hit it first" check all live in core.
4. **Hold Your Fire!:** a pending constraint in the turn flow. Until it is used,
   the opponent's only legal activation is the picked model, and the UI says so.
   It also works online (it's a command like any other).
5. **Trench Mole:** an upgrade option in the 022 builder, with its count rule. It
   is stored per model as `"upgrades": ["trench_mole"]` and gives INFILTRATOR.
6. **Mines:**
   - `MINED` is a state on a terrain piece in the game state, set by Set Mine and
     cleared by detonation or defusing. It is drawn on the piece for both players.
   - Movement checks contact with mined pieces along the path in core.
     - The move stops at the first contact, the injury roll happens (an event in
       the dice tray), and if the model is still standing it may carry on with
       the movement it has left.
     - The movement area and path preview mark mined pieces, so a player sees
       the danger before committing.
     - For an Engineer, a pending decision asks "Defuse the mine?" at contact.
   - Which pieces count as "up to 8" by 8"": by their footprint on the table.
7. **Dug In and Fortify:** COVER that ends when the model moves. That's a flag on
   the model, cleared by any move of its own, and shown on the model's card.
8. **Field Shrine:**
   - Deployed as a small terrain piece (40mm round, impassable, blocks sight up
     to its height).
   - It can be targeted by Shoot, Charge and Fight, and removed by a hit or a
     blast.
   - It counts for morale.
   - Use a simple placeholder shape. There is no model.
9. **Small ones:** Despatch, Ballistic Box Armour, Battlefield Demolition, Survey
   the Land, Heavy Ballistic Shield (check only), and the Shovel as a 2-handed
   melee weapon.
10. **Online and saves:** every new decision is a command, so online play and
    replays stay in step, and the state hash includes the new state (mines,
    Fireteams, Hold Your Fire, dug-in flags, shrines).

## Tests (lean)

One short test each, with small hand-built states and invented public data:
- Fireteam: joint activation ends for both; Concentrated Attack turns the second
  injury roll into a Bloodbath for 3 markers.
- Hold Your Fire!: forces the picked model.
- Trench Mole: count limit in the builder.
- Mines: Set Mine succeeds and marks the piece; a move into contact stops,
  injures and clears the mine; NEGATE MINED passes; a failed defuse detonates.
- Fortify and Dug In: COVER ends after a move.
- Despatch, Ballistic Box Armour and Battlefield Demolition.
- Survey the Land: refuses an infiltrator inside 16".
- Field Shrine: morale bonus capped at +9; a hit removes it.

## Done when

- The test command in `CLAUDE.md` passes with public data only.
- The import report (re-run the importer, or update it) lists no New Antioch
  abilities or keywords as not implemented, apart from campaign-only ones.
- With the private data, you have played a short local match between two built
  warbands using a Fireteam, Hold Your Fire!, a mine and a Field Shrine.
- The report (under about 40 lines) lists any rule the rules file left open, and
  ends with a "How to test by hand" list.

## Out of scope

- Mercenaries and their Fireteam extras.
- Exploration items, the campaign roster (the shrine leaving the roster), and
  other factions.
- Mine markers placed by scenarios.
