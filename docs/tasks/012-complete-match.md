# 012: A complete match

## Goal

Two players can play a whole game from start to finish: pick two warbands, deploy
them on the dummy scenario's table, play 4 turns with morale, and see who won.
Scenarios are data with victory points from a registry, so real scenarios can be
added later without changing code.

Rules reference: `docs/rules/scenarios.md` and `docs/rules/morale.md` (both the
source of truth for this brief), `docs/rules/turn-structure.md`,
`docs/rules/keywords.md` (LEADER, INFILTRATOR). Follow "Compute on demand" in
`docs/design.md`.

## Rulings for this brief

Follow them, and restate them in your report.

1. **Warband files:** a warband is a data file with a name and a list of models,
   each a unit id plus item ids (the brief 011 format). Public invented example
   warbands in `data/warbands/`; private ones may live in `data/private/warbands/`
   and are listed when present. No builder: files only.
2. **Scenario files:** a scenario is a data file in `data/scenarios/`: table size,
   the terrain table file to use, two deployment zones (shapes on the table plane),
   deployment rules (default from `scenarios.md`), number of turns, and a list of
   VP sources by name with their settings. The dummy scenario is the first one.
3. **VP registry:** VP sources are small rules registered by name, scored at end of
   turn, at end of game or on an event. Build the registry and the scoring order
   (end of last turn first, then end of game). The dummy scenario uses none. Add
   one invented example source used only in tests (for example "1 VP per enemy
   model Out of Action at the end of the game") to prove the registry works; do not
   put it in the dummy scenario.
4. **Table:** the dummy scenario uses a 48" × 48" table. Make a simple new terrain
   table for it (a few walls, sandbags, a platform; invented layout) rather than
   the test table, and keep the test table for tests and capture tools.
5. **Deployment:** per `scenarios.md`: the player with more models places first
   (roll-off on a tie, through the dice service), then alternate one model at a
   time, wholly within their own zone, on a position where the model can stop
   (the same check as the end of a move). When one player is done, the other
   places the rest. Then INFILTRATOR models are placed the same way, starting with
   the player who did not place the last model.
6. **INFILTRATOR placement:** anywhere on the table where the model can stop, out of
   line of sight of every enemy model and at least 8" (edge to edge) from the
   closest enemy model. Not limited to the deployment zone.
7. **Placing is a command** like everything else, with undo during deployment.
8. **Turns:** the game runs for the scenario's number of turns, using the existing
   turn and activation flow (who activates first each turn already works).
9. **Morale:** at the end of every turn, after all activations, per `morale.md`.
   Threshold: half or more of the warband's models Down or Out of Action. A 2d6
   success roll through the roll pipeline, with markers offered as for any success
   roll (assumed; say so in the report), +1 die while the warband has a LEADER on
   the table and not Down. First failure: the player chooses (pending decision)
   between Shaken and fleeing. Shaken: all its models' success rolls are risky (the
   existing warband flag), and it must check at the end of the next turn even if
   above the threshold; passing removes Shaken; failing while Shaken means it
   flees.
10. **LEADER** model keyword: registered, used only by the morale check.
11. **INFILTRATOR** model keyword: registered, used only by deployment.
12. **Game end:** after the last turn, score VP and show the result (win, loss or
    draw, with the VP of each player). Earlier, a warband that flees loses at once,
    and a warband with no models left on the table loses at once. The finished
    game accepts no more commands except undo.
13. **Order at the end of a turn:** morale checks (the warband of the player who
    activated first that turn checks first), then end-of-turn VP, then the next
    turn or the end of the game.

## Build

**Core**
- Warband and scenario loading with clear errors.
- Game setup command (scenario, two warbands, seed), deployment commands and
  states, the VP registry, morale, game end. All through commands, pending
  decisions and events; undo, redo and replay across a whole game.
- LEADER and INFILTRATOR on the keyword registry.

**Game**
- **Start screen:** a plain menu (placeholder look, the designer will redo it):
  New game → pick a scenario (only the dummy one for now) and a warband for each
  player → Start. A "Test table" entry keeps the current sandbox for development.
- **Deployment:** the active player's zone shown on the table, the models still to
  place listed in the HUD; click a model, click a spot; illegal spots refused with
  the reason. INFILTRATOR spots shown as allowed or not on hover.
- **During play:** the HUD shows the turn number of the total, each player's VP,
  and Shaken state.
- **Morale:** the check plays in the tray with its reason ("3 of 5 Down or Out of
  Action"); the Shaken-or-flee choice is a prompt.
- **End screen:** winner or draw, VP per player, buttons for New game and Quit.
- Each of these is its own controller or scene, using the seams from brief 008d.

**Tests**
- Loading warbands and scenarios; errors.
- Deployment: order by model count, roll-off on a tie, alternation, one side
  finishing first, zones enforced, INFILTRATOR placed last with the sight and 8"
  rule, undo during deployment.
- Turn count and game end after the last turn.
- Morale: threshold at exactly half, below and above; Down counts; LEADER +1 die
  only when standing; first failure choice; Shaken makes rolls risky; forced
  check next turn; passing clears Shaken; failing while Shaken flees and loses.
- Wiped out loses at once.
- VP registry with the test-only source; scoring order; win, loss, draw.
- Replay of a complete short game from its seed and commands gives the same result.
- All existing tests still pass.

## Done when

- The test command in `CLAUDE.md` passes, with the output in your report.
- In the running game (capture tooling, real mouse clicks; only the new tools and
  any it touches): start screen → choose warbands → deploy both sides with an
  INFILTRATOR → play to a morale check → a Shaken warband → the end screen. A short
  game can be forced with rigged dice.
- `core/` has no scene-tree access, the only random calls are in the dice service,
  and the roll resolver names no specific rule.

## Out of scope

Real scenarios, objectives, glorious deeds, the warband builder, campaigns, the
designer's UI, online play, BLAST and SCATTER.
