# 012: A complete match

## Goal

Two players can play a whole game from start to finish: pick two warbands, deploy
them for the scenario Claim No Man's Land, play 4 turns with morale, objectives and
glorious deeds, and see who won.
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
   VP sources by name with their settings. Two scenarios: Claim No Man's Land (the
   one players use) and the dummy scenario (no VP; for tests and quick games).
3. **VP registry:** VP sources are small rules registered by name, scored at end of
   turn, at end of game or on an event. Build the registry and the scoring order
   (end of last turn first, then end of game).
4. **Table:** a 48" × 48" terrain table for Claim No Man's Land, with its own
   invented layout: five objective pieces (for example two ruined buildings, a
   graveyard, a barricade line, a crater rim) at the five locations in
   `scenarios.md`, plus a few walls, sandbags and a platform between them, and only
   low cover inside the deployment zones. The dummy scenario uses the same table.
   Keep the test table for tests and capture tools.
   - **Objectives:** a scenario marks terrain pieces as objectives. Control per
     `scenarios.md`: more models on, in or within 1" of the piece than the
     opponent; if only one player has models on the piece itself, that player
     controls it. Down models count; Out of Action models do not; a tie controls
     nothing. "On the piece" means standing on its top (or a floor inside it);
     "within 1"" is edge to edge to the piece's shape, in 3D.
   - **Objective VP:** 2 VP per controlled objective at the end of each turn.
   - **Glorious deeds:** each of the seven in `scenarios.md` is a VP source on the
     registry, worth 1 VP at the end of the game. Each player can complete each
     deed once; Hold Your Ground only for the first warband to pass a morale check.
     They are detected from core events (Out of Action with its cause and the
     attack's modifiers, falls with their height and who caused them, blood markers
     placed by attacks, charges with the models charged, morale results, Down at
     activation start). Add whatever these events lack. Who caused a fall: the
     model whose attack produced the Down result that triggered the ledge roll.
5. **Deployment:** per `scenarios.md`: for Claim No Man's Land a roll-off first
   decides who picks a zone. Then the player with more models places first
   (roll-off on a tie, through the dice service), then alternate one model at a
   time, wholly within their own zone, on a position where the model can stop
   (the same check as the end of a move). When one player is done, the other
   places the rest. Then INFILTRATOR models are placed the same way, starting with
   the player who did not place the last model. A scenario can switch this off
   (Claim No Man's Land does: INFILTRATOR models deploy normally).
6. **INFILTRATOR placement:** anywhere on the table where the model can stop, out of
   line of sight of every enemy model and at least 8" (edge to edge) from the
   closest enemy model. Not limited to the deployment zone.
7. **Placing is a command** like everything else, with undo during deployment.
8. **Turns:** the game runs for the scenario's number of turns, using the existing
   turn and activation flow (who activates first each turn already works).
9. **Morale:** at the end of every turn, after all activations, per `morale.md`.
   Threshold: half or more of the warband's models Down or Out of Action. A 2d6
   success roll through the roll pipeline, with no markers (no model makes the
   roll, so none can be spent; confirmed in brief 018), +1 die while the warband has a LEADER on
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
  New game → pick a scenario and a warband for each
  player → Start. A "Test table" entry keeps the current sandbox for development.
- **Deployment:** the active player's zone shown on the table, the models still to
  place listed in the HUD; click a model, click a spot; illegal spots refused with
  the reason. INFILTRATOR spots shown as allowed or not on hover.
- **During play:** the HUD shows the turn number of the total, each player's VP,
  and Shaken state. Objective pieces are marked on the table with who controls
  each; glorious deeds are listed with who completed them; VP scoring plays as tray
  lines.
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
- VP scoring order; win, loss, draw.
- Objective control: more models; on the piece beats within 1"; Down counts, Out of
  Action does not; ties control nothing; 2 VP each at the end of each turn.
- Each glorious deed: done, not done, once per player, Hold Your Ground only
  first.
- Replay of a complete short game from its seed and commands gives the same result.
- All existing tests still pass.

## Done when

- The test command in `CLAUDE.md` passes, with the output in your report.
- In the running game (capture tooling, real mouse clicks; only the new tools and
  any it touches): start screen → choose warbands → deploy both sides with an
  INFILTRATOR (dummy scenario) → play to a morale check → a Shaken warband →
  objectives scored → a glorious deed → the end screen. A short
  game can be forced with rigged dice.
- `core/` has no scene-tree access, the only random calls are in the dice service,
  and the roll resolver names no specific rule.

## Out of scope

Other scenarios, the warband builder, campaigns, the
designer's UI, online play, BLAST and SCATTER.
