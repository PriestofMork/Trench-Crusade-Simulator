# 013: Data importer and New Antioch (core roster and armoury)

## Goal

Real warbands come from the Trench Companion data snapshot instead of being typed
by hand. A tool reads the snapshot and writes our data files into `data/private/`.
New Antioch's eight core units and its armoury become playable, with the keywords
and simple abilities they need. Heretic Legion will use the same importer later.

Source of truth: the snapshot data, unless `docs/rules/` states a house rule (see
"Sources" in `docs/rules/keywords.md`). A readable summary of the New Antioch
entries is in `data/private/sources/New_Antioch_Battlekit.md`. The Synod of
Strategic Prophecy files next to the snapshot are homebrew: ignore them.

Read "Keep testing lean" in `docs/tasks/README.md` first.

## The snapshot

- Location: `C:\Users\nikla\Desktop\Trench Crusade Compendium\trenchcompaniondatasnapshot-main\data\`
  (outside the repo; the tool takes the path as an argument, never hard-coded in
  committed code).
- JSON files: `units/model.json` (profiles: movement, melee, ranged, base, armour,
  keywords, abilities), `units/ability.json`, `units/upgrade.json`,
  `collectable/equipment.json`, `general/keyword.json`,
  `relationships/factionmodelrelationship.json` (costs, limits per faction),
  `relationships/factionequipmentrelationship.json`,
  `relationships/modelequipmentrelationship.json`, `faction/faction.json`,
  `faction/rule.json`.

## Rulings for this brief

Follow them, and restate them in your report.

1. **Importer:** a tool in `tools/` (GDScript run headless, or Python, your choice)
   that reads the snapshot for one faction id and writes units, items and a faction
   file into `data/private/` in our format. Committed code; the output is private.
   It never writes into public `data/`.
2. **Mapping:** keywords and abilities map by snapshot id to our registry names
   through one mapping table in the tool. Anything without a match is still
   imported, marked "not implemented", and listed in an import report the tool
   prints. The game shows a not-implemented ability greyed in the panel and does not
   apply it.
3. **Scope of New Antioch:** the eight core units (Lieutenant, Trench Cleric,
   Sniper Priest, Yeoman, Shock Trooper, Combat Engineer, Mechanised Heavy Infantry,
   Combat Medic) and the armoury: ranged weapons, grenades, melee weapons, armour
   and shields, equipment. Not: mercenaries, Trench Dogs, exploration and Glory
   items, campaign rules (CONSUMABLE has no effect yet), the faction rule
   (Fireteams, brief 015), BLAST and SCATTER (brief 014; those weapons import but
   cannot be used until then, shown as such).
4. **Fixed kit:** units that always carry items (Combat Engineer, Mechanised Heavy
   Infantry with its armour choice, Combat Medic) get them as pre-equipped, not
   removable. Equipment rules (any battlekit, "except Armour", ELITE-only items,
   item limits, "needs a BAYONET LUG weapon") are checked when a warband loads.
5. **New weapon and item keywords:**
   - **+X / -X DICE** on the attack roll, **+X / -X INJURY DICE**, **+X INJURY
     MODIFIER** (a flat number added to the injury total) as generic keywords with a
     value.
   - **IGNORE COVER:** the cover modifier does not apply.
   - **COVER** (on a model or item): the model always counts as in cover.
   - **GRENADE:** no hand, not counted as a weapon carried, usable any number of
     times.
   - **SHIELD COMBO:** a Trench Shield takes no hand alongside this two-handed
     weapon.
   - **BAYONET LUG:** a Bayonet may be taken only with such a weapon.
   - **CUMBERSOME** may be used with a SHIELD COMBO shield.
6. **AUTOMATIC change:** all targets of one Shoot action must be within 6" of each
   other (replaces "within 6" of the last target"). See `keywords.md`.
7. **Abilities in this brief** (the simple ones), each its own file on the ability
   registry:
   - Sniper Priest: **Aim** (exists), **Absolute Faith** (the opponent cannot spend
     blood markers for -dice on its ranged attacks).
   - Trench Cleric: ignores FEAR; **Onward, Christian Soldiers!** (friendly NEW
     ANTIOCH models within 8" have NEGATE FEAR); **God is With Us!** (risky action:
     on a success, one blessing marker on the Cleric or a friendly model within 6").
   - Shock Trooper: **Shock Charge** (charge bonus: roll 2D6, keep the highest);
     **Assault Drill** (ignores HEAVY's penalties for one of its melee weapons; the
     one-HEAVY limit still applies).
   - Combat Medic: ignores FEAR; **Finish the Fallen** (+1 injury die on melee
     attacks against Down targets that are not BLACK GRAIL or DEMONIC); **Expert
     Medic** (+2 dice on Treat).
   - **Medi-Kit Treat** (risky action): remove one blood marker from the model or a
     friendly model within 1", or stand up a Down friendly model within 1".
   - Items: **Combat Helmet** (ignores SHRAPNEL's extra marker), **Gas Mask** (NEGATE
     GAS), **Mountaineer Kit** (+1 die on risky rolls to climb sheer surfaces),
     **Musical Instrument** (friendly models within 4" get +1 die on Dash rolls),
     **Troop Flag** (HELD, gives LEADER), **Martyrdom Pills** (from deployment: NEGATE
     FEAR and -1 injury die on attacks that hit it), **Sniper Rifle: Bull's Eye**,
     **Incendiary Grenades: Liquid Fire** (on a critical the injury roll gains IGNORE
     ARMOUR), **Heavy Shotgun: Tungsten-Orichalcum Alloy Shot** (+1 injury die at
     short range), **Automatic Rifle: Focused Fire** (both attacks at the same
     target), **Submachine Gun: Quick Bursts** (the existing two-Shoot property).
   - **Machine Armour: Steadfast** (Down results become minor hits: a 7–8 result
     places only the blood marker) and **Bulky** (base 40 mm, charge bonus D3 instead
     of D6, cannot use a Trench Shield). Ducal Winged Armour is out (Glory item).
8. **Later briefs:** Lieutenant's Hold Your Fire, the Combat Engineer's mines,
   Fortify, Defuse and Set Mine, the Shovel's Dug In, Heavy Ballistic Shield, Field
   Shrine, Binoculars (needs INFILTRATOR placement rules per item), and the
   Fireteams are brief 015. Import them, mark them not implemented.
9. **Warband files** can now refer to imported units and items. Add one private
   example New Antioch warband (about 700 ducats, a mix of the core units) to
   `data/private/warbands/` so it can be picked on the start screen.

## Build

- The importer and its mapping table; run it for New Antioch.
- The keywords and abilities above, the AUTOMATIC change, Steadfast and Bulky.
- The model panel shows not-implemented abilities and items greyed with a note.
- Public invented test data only where a test needs it.

## Tests (lean)

- Importer: one small hand-made snapshot fixture (invented content, a few entries)
  turns into the expected files; unknown keyword and ability ids are reported.
- One short test per new keyword and ability.
- AUTOMATIC: a target more than 6" from an earlier target of the same Shoot is
  refused.

## Done when

- The test command in `CLAUDE.md` passes (public data only), with the output.
- The importer has been run; the import report (which abilities and keywords are
  not implemented) is in your report.
- The private New Antioch warband loads and can be picked on the start screen.
- A "How to test by hand" list ends your report.
- `git status` shows nothing under `data/private/`; no snapshot content in public
  files.

## Out of scope

See ruling 3 and 8. Also Heretic Legion, the warband builder, multiplayer.
