# 022: Warband builder

## Goal

The owner and their friend can build, edit and save New Antioch warbands in the
game, within the rules, and pick them for a local or online match. Today
warbands are JSON files written by hand.

Read `CLAUDE.md`, `docs/design.md`, "Keep testing lean" in `docs/tasks/README.md`,
`docs/rules/warband-building.md` (new) and `docs/rules/units.md`. The existing
pieces are:
- `core/match/warband.gd`: the file format, and the check against the faction
  when a warband loads;
- `core/units/faction.gd` and `core/units/rules/`: roster, armoury, costs,
  restrictions;
- `game/screens/start_screen.gd`: picking warbands, local and online;
- `game/net/net_match.gd`: online play already sends the warband's file data.

## Rulings

1. **The check lives in core:**
   - One function in `core/` takes a warband and a faction and returns, per model
     and for the whole warband: the cost in ducats and glory, and every rule
     broken, each with a plain reason.
   - The reasons name the unit or item, the limit and the count, for example
     "Automatic Rifle: at most 1 per warband, you have 2".
   - The builder and the loading check (brief 013) use the same function, so they
     never disagree.
   - Budget is part of the warband: `"budget": {"ducats": 700, "glory": 0}`.
     Files without one count as 700 and 0, and old files still load.
2. **The builder screen** opens from the start screen ("Warbands"):
   - **List:** every saved warband with its faction, model count and cost against
     budget. Buttons: New, Edit, Copy, Delete (asks first), and Back.
   - **New:** pick the faction (only New Antioch for now) and a name; the budget
     defaults to 700 ducats and 0 glory and can be changed.
   - **Edit:**
     - The roster is on one side: each unit with its cost and how many you have
       against min and max, with an Add button.
     - The warband is on the other side: each model with its name (editable), its
       items, its cost, and Remove and Copy buttons.
     - Choosing a model shows the items it may take, with costs. Items it cannot
       take are greyed out, with the reason on hover.
     - Pre-equipped items are shown and cannot be removed.
     - Totals at the top: ducats and glory used against budget, and model count.
     - Everything still wrong is listed at the bottom with its reason. A warband
       with problems can still be saved, marked "not legal", but it cannot be
       picked for a match.
   - Changes save when you press Save. Leaving with unsaved changes asks first.
3. **Where warbands are saved:**
   - In the editor (running from the project), to `data/private/warbands/`.
   - In an exported build, to `user://warbands/`.
   - The start screen lists both (and the public examples), as it does now.
   - The file format stays the brief 012 format, plus `"faction"` and
     `"budget"`, so a hand-written file and a built one look the same.
4. **Picking for a match:**
   - Local, host and join show built warbands like any other.
   - Online, the joiner's warband travels to the host as today; the host checks
     it with the same function and refuses it with the reasons if it is not legal.
5. **Figures:** if the brief 020 figures are present, the selected model in the
   builder shows its figure with its items (the fitting room's view, drawn set
   ranged). If they are missing, there's no picture and nothing breaks.

## Tests (lean)

- Cost: unit plus items, a per-unit item cost, and pre-equipped items costing
  nothing.
- One test each: budget exceeded, unit max, unit min (no Lieutenant), item
  warband limit, ELITE-only item on a trooper, and a second armour item. The
  reasons name what is wrong.
- A built warband round-trips through JSON. A file without a budget loads as
  700 and 0.
- Use small invented public data for the tests, not the private faction file.

## Done when

- The test command in `CLAUDE.md` passes with public data only.
- In the game with the private data, you have built a legal 700-ducat New
  Antioch warband in the screen and started a local match with it.
- The report (under about 35 lines) lists every rule the screen enforces, and
  any rule the data or `docs/rules/warband-building.md` left unclear. It ends
  with a "How to test by hand" list.

## Out of scope

- Unit upgrades (Trench Mole), Fireteams (brief 023), mercenaries, exploration
  items, the campaign.
- Other factions.
- Importing Trench Companion exports.
