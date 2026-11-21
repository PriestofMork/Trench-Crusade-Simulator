# 010b: Model keywords

## Goal

Models get the keywords from the "Model keywords" table in `docs/rules/keywords.md`
that need no system the game does not have yet: BLESSED, DEMONIC, FEAR, GOLEM,
REGENERATE, TOUGH and SKIRMISHER. They build on the keyword registry and NEGATE
from brief 010.

FLYING (needs dangerous terrain), INFILTRATOR (needs deployment), FIRETEAM (needs
warband building) and LEADER (needs morale) are out of scope.

Rules reference: `docs/rules/keywords.md` (source of truth, including
"Clarifications (confirmed)"), `docs/rules/attacks.md`, `docs/rules/movement.md`.
Follow "Compute on demand" in `docs/design.md`.

## Rulings for this brief

Follow them, and restate them in your report.

1. **Model keywords in data,** with a value where they have one (`"blessed": 2`),
   through the same registry as weapon keywords. Unknown ones are refused.
2. **BLESSED (X):** the model starts the game with X blessing markers (capped at 6
   like every marker).
3. **DEMONIC:** the model has NEGATE FIRE (brief 010's NEGATE).
4. **FEAR:** melee attacks against the model get -1 die, unless the attacker has
   FEAR itself or NEGATE FEAR. Shown in the tray as "Fear".
5. **GOLEM:** an Out of Action result counts as a Down result instead, unless the
   injury roll was a Bloodbath (6 markers against a standing GOLEM, 3 against a
   Down one) with a total of 9 or more. Its own player can never remove its blood
   markers (REGENERATE or anything later). It has NEGATE FEAR and NEGATE GAS. No
   real model has both GOLEM and TOUGH; if data gives a model both, GOLEM does not
   apply (log a warning, do not refuse).
6. **REGENERATE (X):** at the start of the model's activation, before its first
   action, its player may remove up to X of its blood markers: a pending decision
   offering 0 to X (no more than it has), only asked when it has any. Infection
   markers are not blood markers and stay.
7. **TOUGH:** the model's first Out of Action result of the game, of any kind,
   counts as a Down result instead. Record that it was used; undo restores it.
8. **A converted result is a Down result:** for GOLEM and TOUGH it goes through the
   normal Down handling: one blood marker as for the 7–8 band, Down on Down extra
   blood, the ledge roll, and an activation ending if it is the model's own.
9. **SKIRMISHER:** only while the model is not in melee: when it is declared as a
   charge target, before the charge D6 is rolled, its player rolls a D3 (through the dice service, in the tray) and
   may move it up to that many inches with the normal Move rules, including climbs,
   jumps and drops with their rolls. It must end more than 1" from every enemy.
   The move is a pending decision for the SKIRMISHER's player (they may also
   not move). Then the charger rolls its D6 and the charge is worked out again
   towards the new position, with interposing checked on the new route. The
   charger's declaration stands; only its target's position changed. The D3 move
   is an ordinary move on the shared movement process, rolls included (confirmed).

## Build

**Core**
- Each keyword in its own file on the brief 010 registry: modifier providers,
  result converters on the injury result, an activation-start rule, a charge
  reaction for SKIRMISHER.
- The injury result step gets one hook for "this result becomes another result",
  used by GOLEM and TOUGH, so the roll resolver names neither.
- SKIRMISHER uses the shared movement process (reach field and staged move), not a
  copy, with its end condition as an end-condition setting like Retreat's.
- Undo, redo and replay across all of it.

**Game**
- Model keywords in the selected model panel with their meanings on hover.
- REGENERATE prompt at activation start; SKIRMISHER move with the normal movement
  indicator, limited to the D3 and the end condition, plus a "Don't move" button.
- Tray lines for FEAR, a converted result ("Tough: Out of Action becomes Down").
- Test table: a BLESSED model, a FEAR model and a FEAR attacker, a GOLEM, a TOUGH
  model, a REGENERATE model with blood markers, and a SKIRMISHER that can be
  charged out of melee and one already in melee.

**Tests**
- One test file per keyword, covering its effect and edges: BLESSED cap; FEAR
  against FEAR and against NEGATE FEAR; GOLEM Bloodbath still Out of Action, GOLEM
  REGENERATE removing nothing, GOLEM with TOUGH ignoring GOLEM; TOUGH only once, undo
  restores it; REGENERATE never more than X or than it has; converted results get
  the full Down handling; SKIRMISHER ending more than 1" away, not triggered in
  melee, the charge re-routed, an interposer after the move.
- The roll resolver still names no specific rule or keyword.
- All existing tests still pass.

## Done when

- The test command in `CLAUDE.md` passes, with the output in your report.
- In the running game (capture tooling, real mouse clicks; only the tools for
  attacks and charges): a FEAR penalty in the tray; a TOUGH model surviving; a
  REGENERATE prompt; a SKIRMISHER moving away before a charge and the charger
  following it.
- `core/` has no scene-tree access, the only random calls are in the dice service,
  and the roll resolver names no specific rule.

## Also in this brief

- `tools/capture_charge_008c.gd` fails 3 checks because model 50 (added in brief
  009) stands in the way of model 15's charge on 38. Fix the tool or move the
  model so it passes again, without changing what it checks.
- Registering FEAR lets NEGATE FEAR be used (brief 010's NEGATE only accepts
  registered names); give the GOLEM test model NEGATE FEAR and NEGATE GAS through
  the GOLEM keyword, not by hand.

## Out of scope

FLYING, INFILTRATOR, FIRETEAM, LEADER, skills and other abilities, warband
building, morale and game end.
