# 009: Shooting, fighting and injuries

## Goal

Models can hurt each other. A model gets a full profile and weapons from data; it
can Shoot and Fight; attacks roll to hit and to injure through the existing roll
pipeline, with cover, armour, Down and Out of Action. The free attack hook from
brief 007 is filled with a real melee attack. After this brief two players can
play a skirmish to the last model standing.

**Battlekit is kept to the bare minimum:** plain ranged and melee weapons, one- and
two-handed, with no keywords, no grenades, no shields and no other equipment.
Keywords and the rest of the battlekit come in later briefs.

Rules reference: `docs/rules/attacks.md` (the source of truth for this brief),
`docs/rules/rolls.md`, `docs/rules/markers.md`, `docs/rules/line-of-sight.md`, and
the "Hands" and "Charge bonus" sections of `docs/rules/keywords.md`. Follow
"Compute on demand" in `docs/design.md`.

## Rulings for this brief

Follow them, and restate them in your report.

1. **Profile in data:** each model has Movement, Ranged, Melee and Armour, and a
   list of weapons. Ranged and Melee are dice modifiers on attack rolls; Armour is
   subtracted from the injury total, at most 3.
2. **Weapons in data:** a weapon file (`data/weapons/`) defines each weapon: name,
   kind (ranged or melee), hands (1 or 2), range in inches for ranged weapons, an
   optional attack dice modifier and an optional injury dice modifier. Nothing
   else. Leave room in the format for keywords later (an empty list is fine), but
   build no keyword handling. Exactly four invented test weapons with made-up
   numbers: a one-handed ranged weapon, a two-handed ranged weapon, a one-handed
   melee weapon and a two-handed melee weapon. Never copy official profiles into
   the repo.
3. **Shoot action:** pick one ranged weapon or grenade and a target: an enemy model
   on the table, visible, within the weapon's range (edge to edge, 3D, ignoring
   terrain), not Out of Action. One attack. A model in melee cannot shoot.
4. **Shooting and melee in one activation:** a model that has shot cannot Charge or
   Fight that activation; a model that has charged or fought cannot Shoot. Move and
   Dash are unaffected.
5. **Ranged attack roll:** a success roll with: Ranged characteristic; weapon
   modifier; long range (target more than half the weapon's range away) -1; cover
   -1; elevated +1 (attacker's floor at least 3" above the target's floor); Down
   attacker -1 and markers as already built.
6. **Cover:** per `attacks.md`. Pieces get a `cover_max_base_mm` field (40, 50 or
   60; missing means every size). Only pieces at least 1/2" high count. A target is
   in cover when it is within 1" of such a piece, the piece is at least partly
   between target and attacker, and not every sight sample point on the target's
   base is visible to the attacker. Use the sight module's sample points for the
   last check; "between" means the piece intersects the region between the two
   bases seen from above (the hull of the two base circles is fine).
7. **Shooting into melee:** if the target is in melee, roll a d6 through the dice
   service (shown in the tray). 1–3: the target becomes one of the attacker's own
   models in that melee, picked at random through the dice service if several.
   4–6: the chosen enemy. If the new target is not a legal target (sight, range),
   the attack misses. Modifiers are worked out against the actual target.
8. **Fight action:** only in melee. One attack with each equipped melee weapon, in
   an order the player chooses, each against any enemy the model is in melee with.
   The first is the main-hand attack; every further one gets -1 die (off-hand). A
   model's melee weapons may take at most two hands (two one-handed or one
   two-handed weapon). The player chooses order and targets as a
   pending decision before the attacks start, or one attack at a time; pick what
   fits the existing decision machinery and say which.
9. **Melee attack roll:** a success roll with: Melee characteristic; weapon
   modifier; off-hand -1; defended obstacle -1 (the target within 1" of a cover
   piece that fits its base and lies at least partly between the two models).
10. **Criticals:** an attack roll whose kept dice total 12 or more is a critical:
    +1 die on its injury roll (already in the rules files; check it is wired for
    attacks).
11. **Injury roll:** 2d6 plus dice modifiers (critical +1, melee against a Down
    target +1, weapon injury modifier, blood/infection and blessing markers), then
    Armour subtracted from the total, then the bands in
    `data/rules/core_rules.json`. Down on Down places an extra blood marker. The
    ledge roll from brief 008b applies to Down results from attacks.
12. **Bloodbath:** the attacker's player may spend 6 blood (and infection) markers
    on a standing target, or 3 on a Down one, for one extra base die on the injury
    roll. Offer it in the marker prompt for injury rolls. The roll system must
    allow up to 4 kept dice (brief 010 adds DEADLY).
13. **Out of Action:** the model is removed from the table: no longer drawn, does
    not block sight, cannot be targeted, is not in melee, takes no activation. It
    stays in the game state for morale and undo.
14. **Free attacks on Retreat:** fill the brief 007 hook. Each enemy in melee makes
    one melee attack with one melee weapon of its player's choice (pending decision
    when it has more than one), with the normal modifiers. If the retreating model
    goes Down, its activation ends where it is (already built in 008b).
15. **Charge bonus:** the D6 of a charge is the charge bonus. Nothing new to build;
    note it in code where the D6 is added, so brief 010 can switch it off for HEAVY.
16. **Order of prompts:** unchanged. Opponent's blood markers first, then the rolling
    player's blessing markers; on injury rolls the attacker's player decides blood
    and Bloodbath, the target's player blessing.

## Build

**Core**
- Profile and weapons loaded from data; table files give each model a profile and
  a weapon list.
- Shoot and Fight registered in the action registry (not move actions), with the
  availability rules above and reasons for the HUD.
- Attack resolution as a staged resolution like moves: target check, into-melee
  d6, attack roll, injury roll, result. Each roll is a roll request with its
  context (attacker, target, weapon, attack kind), and every modifier comes from a
  modifier provider. The roll resolver names no rule, weapon or keyword.
- Cover and defended obstacle as queries in `core/sight/` (plain data in, answer
  out), computed only for the attack being made.
- Undo, redo and replay across attacks, including the dice.

**Game**
- A **Shoot** mode controller and a **Fight** mode controller in `game/modes/`, on
  the interface from brief 008d.
- Shoot: choose a ranged weapon (when the model has more than one), then the enemies in
  range and sight are marked, with what the roll needs shown on the selected
  target only: the modifiers (long range, cover, elevated) and the dice. Click,
  confirm, the rolls play in the tray.
- Fight: list the equipped melee weapons, choose order and targets, confirm, the
  rolls play in the tray.
- Selected model panel: show the profile and the weapons with their numbers.
- Out of Action models disappear (or are shown as a faint marker that blocks
  nothing); Down models stay visibly Down.
- Test table: give every model a profile and weapons. Add cases: a target in cover
  behind a sandbag; a target behind a piece too narrow for its 60 mm base; an
  elevated shooter; a shot into a melee with a friendly model in it; a model with
  two one-handed melee weapons (for the off-hand attack); a model with a two-handed
  melee weapon.

**Tests**
- Data loading: profile, weapons, missing fields refused with a clear error.
- Shoot: range edge to edge in 3D; out of sight refused; in melee refused; one
  Shoot per activation; Shoot then Charge refused,
  Charge then Shoot refused, Move then Shoot allowed.
- Ranged modifiers: each one alone and together; long range at exactly half the
  range is not long range.
- Cover: in cover behind a wide enough piece; not with a too-narrow piece for the
  base; not when the piece is behind the target; not when the whole base is
  visible; not when the piece is more than 1" away; pieces under 1/2" ignored.
- Into melee: 1–3 and 4–6 outcomes through the dice; random pick among several
  friendlies; an illegal new target misses.
- Fight: one attack per equipped melee weapon; off-hand -1 on the second;
  defended obstacle; targets among several enemies in melee.
- Criticals: 12+ gives +1 injury die.
- Injury: Armour subtracted after the dice, capped at 3; bands; Down on Down;
  melee against Down +1; a Down result next to a ledge triggers the ledge roll.
- Bloodbath: 6 standing, 3 Down, the extra die, markers removed.
- Out of Action: removed from sight, targeting, melee and activations; restored
  by undo.
- Free attacks on Retreat are real attacks; a Down result ends the retreat.
- The roll resolver still names no specific rule (existing check).
- All existing tests still pass.

## Done when

- The test command in `CLAUDE.md` passes, with the output in your report.
- In the running game (capture tooling, real mouse clicks; only the capture tools
  for this brief and the charge/retreat ones it touches): a shot with long range
  and cover shown in the tray; a shot into melee; a model shot Out of Action; a
  Fight with two weapons and the off-hand penalty; a Bloodbath; a Retreat with real
  free attacks.
- `core/` has no scene-tree access, the only random calls are in the dice service,
  and the roll resolver names no specific rule.

## Out of scope

Weapon keywords, grenades, shields and other equipment, the STRONG ability, hand
limits beyond the simple check above, two Shoot actions per activation, Blast and
ground targets, morale and game end, warband
builder, real miniature models.
