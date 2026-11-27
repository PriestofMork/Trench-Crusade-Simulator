# 014: BLAST and SCATTER

## Goal

Area attacks work. A weapon with BLAST (X) can target a model or a point on the
ground, and hits everything around the point; SCATTER moves a missed blast. This
unlocks New Antioch's Frag Grenades, Grenade Launcher and Satchel Charge, which
brief 013 imported as "cannot be used yet".

Built on brief 013b (items as tag lists). Rules reference: BLAST, SCATTER, FUMBLE,
GRENADE in `docs/rules/keywords.md`; "Shooting into melee"
in `docs/rules/attacks.md`. Read "Keep testing lean" in `docs/tasks/README.md`
and follow "Compute on demand" in `docs/design.md`.

## Rulings for this brief

Follow them, and restate them in your report.

1. **Two kinds of target:** a BLAST weapon may target an enemy model as usual (the
   point is then the centre of its base, at its floor) or a point on any floor of
   the table (the point is on that floor). The player switches between the two in
   Shoot mode. **Grenades cannot target the ground:** a GRENADE with BLAST always
   targets a model.
2. **Ground point needs sight and range:** the attacker must see the point (a sight
   line to a spot 0.1" above the floor) and the point must be within the weapon's
   range, measured from the attacker's base edge to the point.
3. **The attack roll** is made once, against the point:
   - Model target: all the usual modifiers for that model (long range, cover,
     elevation, keywords).
   - Ground point: long range by the distance to the point, elevation against the
     point's floor, no cover. Keywords apply as usual.
4. **On a hit**, every model with any part of its cylinder within X" of the point
   (3D, edge to point) that the point can see (a clear line from the point, 0.1"
   above its floor, to any part of the model's sight cylinder) is hit, friend or
   foe, the attacker included. In addition, every model of the attacker's side
   within 1" of a hit enemy model is hit.
5. **Injury rolls:** one per model hit, each with its own marker prompts and
   Bloodbath choice, in this order: the chosen target first, then by distance from
   the point. Only the chosen model target gets the +1 critical injury die on a
   critical; nobody gets it on a ground point.
6. **Shooting into melee:** a BLAST attack at a model in melee makes no d6 roll for
   who is hit; it resolves normally (everyone in the melee is within the blast
   anyway or not, by ruling 4).
7. **On a miss** without SCATTER, nothing happens.
8. **SCATTER** (the published rule, decided by the owner after the first
   implementation): on a missed attack roll with a total below 7, the opponent moves
   the point exactly (7 - total)" in a direction of their choice, as a pending
   decision for the opponent, to a point on the battlefield, on a terrain piece or
   on a model's base. The point lands on the highest floor beneath its new position,
   and that point must have line of sight to the original target point (both 0.1"
   above their floors). If no such point exists (or every one is off the table),
   the attack misses. Then ruling 4 applies at the new point, with no further
   attack roll (the models there are hit), and no one gets the critical die.
8a. **FUMBLE** (new keyword, see `keywords.md`; only on items that list it): if the
   attack roll totals 2, the attack lands at the attacker's feet. It
   is resolved as a hit against the attacker itself: for a BLAST grenade, ruling 4
   at the centre of the attacker's base; otherwise one injury roll against the
   attacker. No critical die, no scatter. Works on any item that lists FUMBLE, with
   or without BLAST. FUMBLE is not in the Trench Companion data: it is added to
   items through the private overrides file from brief 013b.
9. **Once per game:** an item property `uses_per_game` (the Satchel Charge's Heavy
   Explosive is 1). Register Heavy Explosive as that property in the importer's
   mapping. After its use the weapon is shown as spent.
10. **Out of Action and deeds:** each injury carries the attacker as its cause, as
    for other attacks, so glorious deeds and later rules see who did it.

## Build

**Core**
- The BLAST and SCATTER keywords on the registry; a point target in the attack
  resolution; a "models hit by a blast at point P with radius X" query in
  `core/sight/` (plain data in, list out, computed only for the attack being made
  or previewed).
- The scatter decision for the opponent; `uses_per_game`.
- Remove BLAST and SCATTER from the not-implemented list in the importer mapping
  and re-run the importer.

**Game**
- Shoot mode with a BLAST weapon: a toggle (button and hotkey) between model target
  and ground point. Hovering shows the blast circle on the table and highlights the
  models it would hit (friendly ones in a warning colour). For a ground point, an
  invalid spot (not visible, out of range) shows why.
- Scatter: the opponent sees the ring at exactly the scatter distance around the
  missed point, spots without sight to it shown as invalid, and clicks a spot on
  it; the blast circle follows the mouse along the ring with the highlighted models.
- Tray: the attack roll against the point, "Blast hits: …", then the injury rolls in
  order; for a scatter, "Scattered 3"".

## Tests (lean)

- Models within X" and seen from the point are hit, one just outside is not, one
  behind a wall from the point is not; the attacker's friends within 1" of a hit
  enemy are hit.
- Ground point: refused out of sight or range; no cover; long range by distance.
- Only the chosen target gets the critical die.
- No into-melee d6 for a BLAST attack.
- SCATTER: exactly 7 - total, opponent chooses, the new point needs sight to the
  original one, hits there without a roll; no possible spot is a miss; no scatter
  on a hit.
- `uses_per_game` 1: a second use is refused.
- Grenade with BLAST cannot target the ground.
- FUMBLE: a total of 2 hits the attacker (blast at its feet); an item without
  FUMBLE never fumbles; a FUMBLE item without BLAST fumbles too.

## Done when

- The test command in `CLAUDE.md` passes with public data only, with the output.
- The importer has been re-run; the New Antioch blast weapons are usable.
- Your report ends with a "How to test by hand" list.
- `core/` has no scene-tree access, the only random calls are in the dice service,
  and the roll resolver names no specific rule.

## Out of scope

Other area effects (Smokescreen, gas clouds), New Antioch's special systems (brief
015), multiplayer.
