# 010: Weapon keywords, grenades, shields and Strong

## Goal

Weapons get their keywords. Every keyword in `docs/rules/keywords.md` works,
except BLAST and SCATTER, which need area attacks and come in brief 011. Grenades,
shields (HELD), the two-Shoot weapon property and the STRONG ability come with
them, since several keywords depend on hands.

Rules reference: `docs/rules/keywords.md` (source of truth), `docs/rules/attacks.md`
(including "Clarifications (confirmed)").
Follow "Compute on demand" in `docs/design.md`.

## Principle

Each keyword is a small, separate piece of `core/` registered by name: a modifier
provider, a roll reaction, an action availability rule, or a weapon property read
by the attack resolution. Weapons list keywords in data, with a value where the
keyword has one (`"automatic": 3`). Adding a keyword later must not need changes to
the roll resolver or to other keywords. An unknown keyword in data is refused with a
clear error.

## Rulings for this brief

Follow them, and restate them in your report.

1. **ARMOUR PIERCING:** the target's Armour counts as 1 lower (not below 0) for
   this injury roll. Several sources stack.
2. **IGNORE ARMOUR:** the target's Armour counts as 0.
3. **ASSAULT:** shooting with this weapon does not stop the model charging or
   fighting that activation, and having charged or fought does not stop it
   shooting with this weapon.
4. **AUTOMATIC (X):** one Shoot action makes X ranged attacks in a row with this
   weapon, each a full attack (its own sight, range, cover, into-melee d6, rolls).
   The first goes against the declared target. Each later one goes against the
   same target or any enemy within 6" of the target of the attack just made,
   including earlier targets; the player chooses as a pending decision. If no
   legal target is left, the remaining attacks are lost.
5. **BLOCK:** a model attacking the owner of this weapon in melee gets -1 die if it
   charged the owner this activation (the charged models recorded since brief 007).
6. **CLEAVE (X):** this weapon makes X melee attacks instead of one, against the
   same or different enemies in melee, chosen one at a time. All attacks of the
   main-hand weapon are main-hand; all attacks of an off-hand weapon are off-hand.
   On a free attack against a retreating model, CLEAVE applies.
7. **CRITICAL:** a critical with this weapon gives +2 injury dice instead of +1.
8. **CUMBERSOME:** always takes two hands, even for a STRONG model.
9. **DEADLY:** one extra base die on the injury roll (3d6; 4d6 with a Bloodbath).
10. **FIRE, GAS, SHRAPNEL:** after the injury roll, one extra blood marker on the
    target, even when the injury roll itself placed none (ruling 24), unless the
    target went Out of Action. Each is a separate keyword with the same
    effect for now (later rules may treat them differently).
11. **FLAMETHROWER:** no attack roll: the attack hits automatically and can never be
    a critical. Sight, range and shooting into melee still apply. Show the auto-hit
    in the tray.
12. **HEAVY:** a model may carry at most one HEAVY weapon (data check). It charges
    with its Movement only, no D6. In one activation the model either takes move
    actions or shoots with the HEAVY weapon, not both: after a move action, Shoot
    with it is unavailable; after shooting with it, move actions are unavailable.
    Standing up is not a move action.
13. **PISTOL:** counts as a melee weapon (takes a melee hand) and a ranged weapon
    (takes a ranged hand). A model in melee may Shoot a PISTOL, but only at an enemy
    it is in melee with; that shot does not use the shooting-into-melee d6. As a
    melee attack in a Fight, the attack uses the better of the Melee and Ranged
    characteristics (no prompt). Shooting it and fighting with it in one activation
    is still blocked by the shoot/melee rule unless the weapon has ASSAULT.
14. **RELOAD:** the activation ends once the Shoot action with this weapon is
    resolved (after all AUTOMATIC attacks).
15. **RISKY:** the attack roll is risky: if it fails, the activation ends after
    this attack.
16. **SHOTGUN:** at long range, the -1 die moves from the attack roll to the injury
    roll.
17. **HELD:** the item takes one melee hand and one ranged hand at all times.
    Shields are equipment with HELD and no other effect for now.
18. **Hands:** each model has melee hands and ranged hands as profile values, both
    defaulting to 2. Data loading refuses a model whose weapons and equipment need
    more. Grenades take no hand.
19. **STRONG:** a model keyword, in data. It has NEGATE HEAVY (ruling 25), and may
    carry one two-handed melee weapon in one melee hand, unless the weapon is
    CUMBERSOME.
20. **Main hand:** when a two-handed melee weapon is carried (with STRONG), it must
    be the main-hand attack and go first.
21. **Grenades:** a weapon kind. Used with the Shoot action like a ranged weapon,
    with a range. Grenades with BLAST wait for brief 011; the test grenade has no
    BLAST.
22. **Two Shoot actions:** a weapon property (`shoot_actions: 2`). After the first
    Shoot with it, Shoot is available once more that activation, with that weapon
    only.
23. **"Within" includes the exact distance.** Two models exactly 1" apart are in
    melee (this changes brief 007's choice: the melee zone, Move and Dash not
    entering it, failed charges stopping outside it, Retreat ending outside it). A
    target exactly at a weapon's range is in range (already so).
24. **Injury total of 1 or less:** no effect, not even a blood marker (Armour can
    bring the total this low). The band table in `data/rules/core_rules.json` gets
    the extra band.
25. **NEGATE (X):** a model keyword. The model ignores keyword X wherever it would
    apply to or because of it: on its own weapons (NEGATE HEAVY, NEGATE
    CUMBERSOME) and on attacks against it (NEGATE FIRE, NEGATE GAS). Build it
    generically, so any keyword name works. Other model keywords are brief 010b.

## Build

**Core**
- The keyword registry and every keyword above, each in its own file, with the
  attack resolution reading weapon properties only through it.
- Equipment items (for shields) in data, with HELD; abilities on models in data,
  with STRONG.
- Hand checks at data loading.
- Undo, redo and replay across everything new (AUTOMATIC chains in particular).

**Game**
- Weapon keywords shown in the selected model panel, each with its one-line
  meaning on hover.
- Tray lines name the keyword behind each modifier ("Armour Piercing: Armour 2 →
  1", "Shotgun: long range on injury").
- AUTOMATIC: after each attack the legal next targets are marked; click one.
- Test weapons: invent one weapon per keyword or small group of keywords, with
  made-up numbers and names. Give the test-table models loadouts that exercise
  them, including a STRONG model with a two-handed weapon and a one-handed one,
  a model with a shield, a HEAVY shooter, a PISTOL model in melee, and two
  different one-handed melee weapons on one model.

**Tests**
- One test file per keyword or group, covering its effect and its edges (for
  example AP not below 0, IGNORE ARMOUR with AP, FLAMETHROWER never critical,
  RISKY only on failure, HEAVY both directions, AUTOMATIC with no target left,
  CLEAVE on a free attack).
- Hands: legal and illegal loadouts, a model with other hand counts, STRONG,
  CUMBERSOME, HELD, grenades.
- Exactly 1" apart is in melee; the existing melee, charge and retreat tests are
  updated for it.
- Injury total of 1 or less places nothing; FIRE still adds its marker.
- NEGATE: NEGATE HEAVY on a STRONG model; NEGATE FIRE on the target.
- Unknown keyword refused.
- The roll resolver still names no specific rule or keyword.
- All existing tests still pass.

## Done when

- The test command in `CLAUDE.md` passes, with the output in your report.
- In the running game (capture tooling, real mouse clicks; only the attack capture
  tools): an AUTOMATIC chain switching target; an Armour Piercing hit shown in the
  tray; a FLAMETHROWER auto-hit; a RELOAD ending the activation; a PISTOL shot in
  melee; a Fight with CLEAVE.
- `core/` has no scene-tree access, the only random calls are in the dice service,
  and the roll resolver names no specific rule.

## Out of scope

BLAST, SCATTER and ground targets (brief 011), model keywords other than STRONG
and NEGATE (brief 010b),
warband building and points, morale and game end.
