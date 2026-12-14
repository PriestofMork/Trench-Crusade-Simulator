# 026: Random scenarios (generator, deployments, first victory conditions)

## Goal

At match setup, players can choose **Random scenario**:
- the game rolls (or lets them pick) a deployment, a battlefield type, a victory
  condition and four glorious deeds;
- it shows a short briefing;
- the match is then played under those rules, locally and online.

This brief builds the generator, all six deployments, two victory conditions
(Attritional Battle and Take and Hold) and the 12 glorious deeds. Brief 027 adds
the other four victory conditions.

**Read first:**
- `CLAUDE.md` and `docs/design.md`
- "Keep testing lean" in `docs/tasks/README.md`
- `docs/rules/scenarios.md`
- `docs/rules/random-scenarios.md` (new: the rules for this brief, in our own
  words)
- how Claim No Man's Land is built: `data/scenarios/claim_no_mans_land.json`,
  `core/match/scenario.gd`, `core/match/deployment.gd`, `core/match/objectives.gd`
  and `core/match/vp/`

## Rulings

1. **Follow `docs/rules/random-scenarios.md`.** Its "(ruling)" lines are decisions.
   If something isn't answered there, stop and report it; don't guess.
2. **Scenario data:**
   - A rolled scenario becomes an ordinary scenario description. It is built from
     parts (deployment, victory condition, deeds) that are each data plus small
     registered rules, like the existing VP sources.
   - Claim No Man's Land keeps working unchanged.
   - Saves, replays and online play carry the rolled parts, not a re-roll.
3. **Rolling:**
   - Rolls go through the seeded dice service, and they're shown in the dice tray
     and the event log.
   - At setup each part has a Roll button and a dropdown to pick it by hand.
   - **Online:** the host rolls; the joiner sees the result before both confirm.
4. **Deployment:**
   - **Zones:** drawn on the table as now. Fog of War draws all four zones.
     Long-Distance Battle draws triangles, so zones can no longer be only
     rectangles.
   - **Splitting the warband** (Tunnels, Fog of War, Chance Encounter): each
     player assigns models to groups on a setup step before deployment. Its rules
     are checked, and its Confirm stays disabled with a reason until they are met.
   - **Reinforcements:** they sit off the table in a "Reserves" list on the roster
     panel. When a player activates one, they place it under the deployment rules.
     The UI shows where it may go, and the activation then goes on as normal.
   - **Forced activations:** Fog of War turn 1 and Chance Encounter turns 1–2 make
     the reserve activations compulsory. End turn is refused with a reason until
     they are done.
   - **Tunnels:** each player places a tunnel marker in a setup step. Tunnel
     reinforcements can't Dash. Any not placed by the end of turn 3 are taken Out
     of Action, with an event-log line.
   - **Fog of War zone roll:** the D6 is rolled when the reinforcement is
     activated. On 1 or 6 a player chooses the zone; on 1 it is the opponent,
     which is a pending decision.
   - **Game length:** the end-of-turn-5 roll is shown in the dice tray.
5. **Take and Hold markers:** players place them alternately in a setup step.
   - Placement checks the rules (more than 6" from the edge, from either zone and
     from other markers), with a reason when a spot is refused.
   - Markers use the existing objective display and control code where it fits.
   - Their control rule is "more friendly models within 1"". It is not Claim No
     Man's Land's terrain-piece rule.
6. **Attritional Battle VP:** use the model's full cost from its warband,
   including kit and upgrades, plus the Legionnaire upgrade from brief 024.
7. **Glorious deeds:**
   - Add the 12 deeds of the two groups. Reuse Cast Them Down and Bloodletting.
   - Each is a small VP source.
   - The match UI lists the scenario's four deeds and ticks each one off per
     player when it is completed. Each completion also gets an event-log line.
8. **Victory conditions not built yet:** Breakthrough, Over the Top, Retrieve and
   Sabotage are listed in the dropdown but greyed out ("brief 027"). The roller
   skips them as the rules file says.
9. **Infiltrators:** follow each deployment's line in the rules file. This
   includes "more than 8" from the enemy tunnel marker".
10. **Online and saves:** every new choice is a command. The state hash covers
    groups, reserves, markers, deeds completed and the rolled parts.

## Tests (lean)

One short test each:
- The roller: re-rolls banned or unbuilt victory conditions, and picks 2 + 2
  deeds with no repeats.
- Each of the six deployments' zone shapes contains a given point, or doesn't.
- Group rules: Tunnels' odd model goes in the first group, Chance Encounter's in
  the second, and Fog of War's 40mm rule holds.
- Reinforcement placement: refused outside the allowed area, and Tunnels
  reinforcements can't Dash.
- Tunnels collapse at the end of turn 3.
- Fog of War: compulsory activation blocks End turn, and the D6 zone result is
  applied.
- The end-of-turn-5 roll ends the game on 1–2.
- Take and Hold: marker placement limits, control, and turn-3 and end-of-game
  scoring.
- Attritional VP: ducats ÷ 10 and glory ÷ 3, both rounded up.
- One test per new glorious deed.
- A rolled scenario survives save and load.

## Done when

- The test command in `CLAUDE.md` passes.
- In the running game you have played a short local match of each deployment, at
  least to turn 2. Two of those matches use Attritional Battle and Take and Hold.
- The report is under about 40 lines. It lists any rule the rules file left open
  and ends with a "How to test by hand" list.

## Out of scope

- Breakthrough, Over the Top, Retrieve and Sabotage (brief 027).
- Difficult terrain.
- Terrain set-up rules for battlefield types, and map tags.
- The other named scenarios.
- Campaign.
