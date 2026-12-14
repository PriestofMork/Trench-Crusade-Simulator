# Random scenarios

A random scenario combines four rolled parts: a deployment, a battlefield type, a
victory condition and four glorious deeds. This file is our own wording. The
sources are the Trench Companion data (`data/scenario/gen_scenarios_*.json`,
`glorious_deeds.json`) and the deployment maps on its Random Scenario page.

Lines marked **(ruling)** are this project's reading where the source is not
exact. Anything this file doesn't cover falls back to `scenarios.md`.

## Table

- The table is 48" × 48", as in `scenarios.md` **(ruling)**.
- The maps are not drawn to scale, so only their labelled distances count.
- West and East are the table's left and right edges, as in Claim No Man's Land.

## Rolling the scenario

- **Deployment:** roll D6, using the numbers in the list below.
- **Battlefield:** roll D6. 1–3 is No Man's Land, 4–5 Decimated Ruins, 6 Trench
  Lines. That matches the data's 50 / 33 / 16 weights **(ruling)**.
- **Victory condition:** roll D6, using the numbers in the list below.
  - If the result is banned with the rolled deployment, roll the victory
    condition again. Over the Top is banned with Chance Encounter.
  - If the result isn't built yet, roll again too, and say so in the scenario
    briefing.
- **Glorious deeds:** pick 2 at random from group A and 2 from group B, with no
  repeats **(ruling, matches every generated example seen)**.
  - The "Victorious" deed (group C, "win the game") is not used.
- **Choosing instead:** players may set any of the four parts by hand instead of
  rolling.

## Deployments

All of them start the same way. Roll off; the winner picks one of the two zones.
Except where noted, placing models follows the default in `scenarios.md`.

**Game length** is 6 turns, with a roll for Standard, Flank Attack, Tunnels and
Fog of War: at the end of turn 5, roll D6, and on 1–2 the game ends.

1. **Standard Deployment:**
   - **Zones:** 12"-deep strips along the West and East edges, 24" apart.
   - **Infiltrators:** they may use their own deployment rules.
2. **Flank Attack:**
   - **Zones:** 12" deep along the West and East edges, but only half the edge
     long (24"). The West zone is in the north half and the East zone in the south
     half, so they sit in opposite corners **(ruling, read from the map)**.
   - **Infiltrators:** they may use their own deployment rules.
3. **Tunnels:**
   - **Zones:** as Standard.
   - **Tunnel markers:** after the zones are chosen, the roll-off winner places a
     tunnel marker in the loser's half of the table, more than 6" from the loser's
     zone. Then the loser does the same in the winner's half.
   - **Splitting the warband:** each warband splits into two equal groups, with
     the odd model in the first group. The first group deploys normally. The
     second group are reinforcements.
   - **Reinforcements:** from turn 1, a player may activate a reinforcement. It is
     placed within 6" of its own player's tunnel marker and more than 1" from
     enemies, then takes its activation, but it cannot Dash.
   - **Collapse:** reinforcements not placed by the end of turn 3 count as taken
     Out of Action, for every rule.
   - **Infiltrators:** they may use their own rules, but must be more than 8" from
     the enemy tunnel marker.
4. **Fog of War:**
   - **Zones:** four, each 12" deep and covering the middle 24" of its edge
     (North, East, South, West). The corner squares are in no zone. The roll-off
     winner picks West or East; the opponent takes the other one.
   - **Splitting the warband:** each warband is split into a starting group and
     reinforcements. The starting group must have more models, and every model on
     a base of 40mm or more must be in it. The starting group deploys normally in
     the player's zone.
   - **Reinforcements:** in turn 1, every reinforcement must be activated.
     - When one is activated, roll D6: 1, the opponent picks the zone; 2, North;
       3, East; 4, South; 5, West; 6, the player picks.
     - It is placed wholly in that zone, touching the table edge, and more than 1"
       from enemies, then takes its activation.
   - **Infiltrators:** those in the starting group may use their own rules.
5. **Chance Encounter:**
   - **Zones:** 9"-deep strips along the West and East edges, 30" apart.
   - **Turns 1 and 2:** each warband splits into two equal groups, with the odd
     model in the second group. In turn 1, only the first group is activated, and
     all of it must be.
     - Each model is placed on activation, wholly in its own zone, touching the
       table edge, and more than 1" from enemies.
     - In turn 2 the second group comes in the same way, and the turn-1 models may
       also activate.
   - **Infiltrators:** they must deploy normally.
   - **Game length:** exactly 6 turns.
6. **Long-Distance Battle:**
   - **Zones:** right-angled triangles in the north-west and south-east corners,
     each with 8" legs along both table edges **(ruling, read from the map's
     labels; the owner should check it)**.
   - **Infiltrators:** they may use their own rules.
   - **Game length:** exactly 6 turns.

**Reinforcements and turn order:** a reinforcement is activated like any other
model. The player picks it on their go in the alternation and places it first
**(ruling)**. It counts for morale from the start of the game **(ruling)**.

## Battlefield types

- **What they set:** the source only uses them for how terrain is set up. Here,
  the type is shown in the briefing and players pick any map. Nothing is checked
  **(ruling)**.
- **Later:** maps may get a type tag, so the picker can suggest matching ones.

## Victory conditions

Every victory condition: a warband that flees loses at once. Otherwise, the
player with the most VP at the end of the game wins.

1. **Attritional Battle:**
   - **Enemy models taken Out of Action:** score VP for the model's full cost,
     including its kit and upgrades. That is its ducats ÷ 10 and its glory ÷ 3,
     each rounded up, then added together.
   - **Glorious deeds:** each one completed is worth 10 VP.
2. **Breakthrough:** not built yet (brief 027).
3. **Over the Top:** not built yet (brief 027).
4. **Retrieve:** not built yet (brief 027).
5. **Sabotage:** not built yet (brief 027).
6. **Take and Hold:**
   - **Setting up:** after the map is chosen, 6 objective markers are set up.
     - Players roll off, then take turns placing them, winner first.
     - Each must be more than 6" from a table edge, from either deployment zone
       and from other markers. A marker that can't be placed is dropped.
   - **Control:** a player controls a marker if they have more models within 1" of
     it than the enemy. Down models count.
   - **Scoring:**
     - At the end of turn 3: 3 VP per marker controlled.
     - At the end of the game: 5 VP per marker controlled, and 1 VP per glorious
       deed.

## Glorious deeds

Each player can complete each deed once.

**Group A**
- **Risk It All:** a friendly model passes two risky rolls in one activation,
  each a success or critical success.
- **Live Dangerously:** one friendly model takes two Retreat actions during the
  game.
- **Killer Instinct:** one friendly model takes two enemy models Out of Action
  with melee attacks during the game.
- **No Escape:** a friendly model charges, successfully, an enemy model it had no
  line of sight to at the start of its activation.
- **Cast Them Down:** a friendly model makes an enemy model fall 3" or more. This
  one already exists.
- **Show of Mercy:** a friendly model takes a Retreat action while within 1" of
  an enemy model that is Down.

**Group B**
- **Bloodletting:** an attack by a friendly model places the sixth blood marker
  on an enemy model. This one already exists.
- **Reaper:** one friendly model takes three enemy models Out of Action.
- **Sharpshooter:** a friendly model takes an enemy model Out of Action with a
  ranged attack that had both the long range and the cover modifier. BLAST
  attacks, and attacks that hit without a success roll, don't count.
- **Feigned Retreat:** a friendly model takes a Retreat action, then later in the
  same activation hits, with a ranged attack, an enemy it was within 1" of at the
  start of that activation.
- **Fickle Luck:** a warband spends 2 or more blood markers to penalise one
  success roll of an enemy model.
- **Head Hunter:** one friendly model takes two enemy models Out of Action with
  ranged attacks during the game.
