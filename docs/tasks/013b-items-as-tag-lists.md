# 013b: Items and units as tag lists

## Goal

Make the data easy to write and change by hand. Today an item has separate fields
(`category`, `hands`, `range`, `attack_dice`, `injury_dice`, `armour`,
`shoot_actions`) plus a `keywords` list. Replace them with **one list of tags**,
where type, hands, range and numbers are tags like any keyword. Add a private
**overrides file** so the project owner can add or change tags (house rules, keywords
missing from the Trench Companion data) without editing imported files.

No rule changes: the game plays exactly as before.

Read "Keep testing lean" in `docs/tasks/README.md` and "Keywords are listed, never
implied" in `docs/rules/keywords.md`.

## Rulings for this brief

Follow them, and restate them in your report.

1. **Item tags:** an item file has `name`, `tags`, and the builder fields (`cost`,
   `limit`, `restrictions`), nothing else. Examples (invented):
   - `["MELEE", "1-HANDED", "CRITICAL"]`
   - `["MELEE", "2-HANDED", "+1 INJURY MODIFIER", "HEAVY"]`
   - `["RANGED(24)", "2-HANDED", "BAYONET LUG"]`
   - `["RANGED(12)", "1-HANDED", "PISTOL"]`
   - `["GRENADE", "RANGED(8)", "BLAST(2)", "FUMBLE"]`
   - `["ARMOUR(1)"]`, `["SHIELD", "ARMOUR(1)", "HELD"]`, `["EQUIPMENT"]`
   - `["RANGED(16)", "2-HANDED", "SHOOT ACTIONS(2)"]`
2. **Type tags:** MELEE, RANGED(X), GRENADE, ARMOUR(X), SHIELD, EQUIPMENT. An item
   may have more than one (PISTOL weapons are RANGED and usable in melee through the
   PISTOL keyword as now). Hands: 1-HANDED, 2-HANDED; none means no hand.
3. **Number tags:** +X DICE / -X DICE, +X INJURY DICE / -X INJURY DICE, +X INJURY
   MODIFIER, ARMOUR(X), RANGED(X), SHOOT ACTIONS(X), USES PER GAME(X), and the
   existing valued keywords (AUTOMATIC(X), CLEAVE(X), BLAST(X), REGENERATE(X), ...).
   One parser for "NAME" and "NAME(X)" and "+X NAME"; spelling as in
   `docs/rules/keywords.md`, case-insensitive.
4. **Every tag is a registry entry.** The type, hand and number tags are registered
   like keywords (most are plain properties read by the existing code). Unknown tags
   are refused at load, as unknown keywords are now.
5. **Units the same way:** a unit file's keywords and abilities become one `tags`
   list (`["NEW ANTIOCH", "ELITE", "TOUGH", "REGENERATE(1)", "Aim"]`), beside its
   profile numbers, base, hands, fixed kit, loadout rules and builder fields.
   Abilities stay named entries on the ability registry; the loader tells keywords
   and abilities apart by registry lookup.
6. **Overrides file:** `data/private/overrides.json` (and a public
   `data/overrides.json` for invented test data): per item or unit id, tags to add
   and tags to remove. The loader applies it after loading. The importer never
   writes it. First entry (private): the Shovel as `MELEE`, `2-HANDED` (house
   rule from brief 013). FUMBLE is an ordinary keyword the project owner adds to
   items through this file when needed; add no FUMBLE entries now.
7. **Importer:** writes the new format. Re-run it for New Antioch.
8. **Convert** all public data (items, units, warbands unaffected, test table) to the
   new format; remove the old fields and their parsing. No support for the old
   format.
9. **Model panel:** shows the tags in the order: type, hands, range and numbers,
   then keywords, each keyword with its meaning on hover as now.

## Tests (lean)

- The tag parser: plain, valued, signed, case.
- An item and a unit loaded from tags give the same properties as before (one or
  two representative files).
- Unknown tag refused. Overrides add and remove tags.
- All existing tests pass after conversion.

## Done when

- The test command in `CLAUDE.md` passes with public data only, with the output.
- The importer has been re-run and the New Antioch warband still loads.
- `git status` shows nothing under `data/private/`.
- Your report ends with a short "How to test by hand" list (mostly: the panel shows
  tags; the warband still plays as before).

## Out of scope

Any rule change, BLAST and SCATTER (brief 014), a data editor UI.
