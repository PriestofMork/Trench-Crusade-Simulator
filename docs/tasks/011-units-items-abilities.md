# 011: Units, items and abilities as data

## Goal

A model on the table is no longer a hand-written profile with a weapon list. It is
a **unit** (base profile, keywords, abilities, equipment rules) plus the **items**
it carries (weapons, armour, shield). Abilities get a registry like keywords. Two
real units are built as the first examples: the Sniper Priest and the Stigmatic
Nun. There is no warband builder yet, but the data has the shape the builder will
need, so it is not redesigned later.

Rules reference: `docs/rules/units.md` (the shape), `docs/rules/keywords.md`,
`docs/rules/attacks.md`. The real units and items are described in
`data/private/README.md`. Follow "Compute on demand" in `docs/design.md`.

## Public and private data

- `data/private/` is gitignored. Real units and items go there, in the same format
  as the public data. Never copy them into public `data/`, tests or tools.
- The public `data/` gets invented example units and items (different names and
  numbers) that exercise the same features, so tests and the test table work in a
  fresh clone without the private folder.
- The game loads private data when it is present, and runs without it. A table
  file may refer to private units; with the private folder missing, those models
  are skipped with a warning.

## Rulings for this brief

Follow them, and restate them in your report.

1. **Unit data:** name, base size, Movement and movement type, Ranged, Melee,
   Armour, melee and ranged hands (default 2), keywords (faction, rank such as
   ELITE or TROOPER, model keywords), abilities, equipment rules, pre-equipped
   items, and builder fields (ducat cost, limit, restrictions) that may be empty.
   Faction and rank keywords are stored and shown; they have no effect yet except
   where an item restriction names them.
2. **Equipment rules:** a unit either allows everything, or restricts a category to
   a list of items (the Stigmatic Nun: ranged weapons and grenades only from a
   list). Data loading refuses a model whose items break its unit's rules or an
   item's own restriction (Reinforced Armour: ELITE only).
3. **Items:** one catalogue for weapons, grenades, armour, shields and equipment,
   replacing the separate weapon and equipment files from 009/010 (move the
   existing invented items into it). Each item: id, name, category, hands, numbers,
   keywords, and builder fields (cost, restrictions) that may be empty.
4. **Armour:** an armour item adds its value to the model's Armour; a model wears at
   most one armour item. A shield adds its value too, can be combined with armour,
   and has HELD. Total Armour then goes through keywords and the cap of 3 as now.
5. **A model on a table** is a unit id plus a list of item ids (plus position and
   player). Its profile comes from the unit; nothing is copied into the table
   file. Convert the test table to this.
6. **Ability registry:** abilities are named, each in its own file, registered like
   keywords, and refused when unknown. An ability can be a modifier provider, a
   reaction, an action, or an activation rule.
7. **Aim** (Sniper Priest): an action, once per activation, shown as "Aim". It makes
   a risky success roll with +2 dice. On a success, every ranged attack the model
   makes for the rest of this activation gets +2 dice (tray line "Aim"). On a
   failure the activation ends (risky).
8. **Agile** (Stigmatic Nun): +1 die on its climb rolls, jump rolls and Dash rolls.
9. **Blessed Stigmata** (Stigmatic Nun): each blood marker removed by REGENERATE
   gives the model one blessing marker (cap 6).
10. **REGENERATE becomes automatic:** at the start of the model's activation it
    removes up to X blood markers with no prompt (brief 010b built a prompt;
    remove it). Still never for a GOLEM. Show it as a tray line.
11. **New weapon keyword IGNORE LONG RANGE:** the long range penalty does not apply.
12. **AUTOMATIC in melee:** a weapon with AUTOMATIC and PISTOL makes one attack when
    used in melee; AUTOMATIC only applies to ranged attacks.
13. **Real items** from `data/private/README.md`: Pistol, Automatic Pistol, War
    Cross, Standard Armour, Reinforced Armour, Trench Shield. Real units: Sniper
    Priest, Stigmatic Nun. All in `data/private/`.
14. **Game panel:** the selected model panel shows the unit name, its profile with
    item bonuses folded in (Armour shown as "1 (Standard Armour)"), keywords,
    abilities with their rule text on hover, and items.

## Build

**Core**
- Unit and item catalogues loaded from public and private data, with clear load
  errors (unknown unit, unknown item, broken equipment rule, too many hands, two
  armour items).
- Model state built from unit + items.
- Ability registry and the three abilities above; REGENERATE change; IGNORE LONG
  RANGE; AUTOMATIC in melee.
- Undo, redo and replay across Aim.

**Game**
- Aim as an action button (and hotkey) when the model has it.
- The panel per ruling 14.
- Test table: converted to unit + items. Add invented example units in public
  data, and, when private data is present, a Sniper Priest and two Stigmatic Nuns
  (one with Automatic Pistol and Trench Shield, one with War Cross and Standard
  Armour) placed where they can shoot, climb and dash.

**Tests** (using only public invented data)
- Loading: units and items; each load error; private folder missing is fine.
- Armour from unit, armour item and shield; two armour items refused; ELITE-only
  item refused on a TROOPER; restricted ranged list refused.
- Profile comes from the unit, not the table.
- Aim: success gives +2 dice on every ranged attack that activation and not the
  next; failure ends the activation; once per activation.
- Agile on climb, jump and Dash rolls, not on others.
- Blessed Stigmata with REGENERATE; nothing for a model without REGENERATE.
- REGENERATE automatic, no prompt; GOLEM still excluded.
- IGNORE LONG RANGE; AUTOMATIC PISTOL in melee makes one attack.
- All existing tests still pass.

## Done when

- The test command in `CLAUDE.md` passes, with the output in your report.
- In the running game with the private data present (capture tooling, real mouse
  clicks; only the tools for attacks and the new ones): an Aim followed by a shot
  with the +2 in the tray; a Stigmatic Nun's Dash with Agile in the tray; a
  REGENERATE with Blessed Stigmata; the panel for each real unit.
- A fresh-clone check: with `data/private/` moved away, the tests pass and the game
  starts.
- `core/` has no scene-tree access, the only random calls are in the dice service,
  and the roll resolver names no specific rule.
- `git status` shows nothing under `data/private/` (it is ignored).

## Out of scope

The warband builder, ducat costs and limits in use, other units and items, skills,
the full armoury, deployment and match flow (brief 012).
