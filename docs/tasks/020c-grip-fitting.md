# 020c: Fitting by grips: hands and weapons meet automatically

## Goal

Replace how weapons are placed on figures. The owner marks **where each hand
holds** on each figure pose, and **where each weapon is held** on each weapon,
once. The game then clips weapons into hands by lining those marks up, so a new
weapon or a new pose fits without placing every pair by hand. Poses that cannot
hold a weapon show up clearly, so the owner knows which new models to ask for.

This replaces the placements of brief 020b (item, kind, marker). The two sets,
drawn and sheathed, and when each is drawn, stay as they are (020b rulings 1 and
2). Read `CLAUDE.md`, "Keep testing lean" in `docs/tasks/README.md`, briefs 020
and 020b and their hand-over notes, and `game/views/figures/`.

## The marks

A **mark** is a point with an optional direction: a **pole** (a line through the
point, the way a stick lies in a closed fist, or along a staff) or just a
**point** (where a hand only touches, like a palm under a barrel).

1. **On each figure pose (hands):**
   - **Right hand, left hand:** each a pole or a point, plus a **front** arrow
     across the pole (where the knuckles face), which settles the roll. A pose may
     leave a hand unmarked: it cannot hold anything.
   - **Sheath marks:**
     - a back pole for a long weapon slung across the back;
     - a back point for a shield;
     - a left and a right hip pole for a sword, pistol or knife.
     Each sheath mark also has a front arrow.
2. **On each weapon (grips):**
   - **Main grip:** a pole, such as a sword's handle, a pistol grip or a rifle's
     wrist, with an **up** arrow for the weapon's top (sights or blade edge).
   - **Support grip** (optional): a pole or a point for the second hand, such as a
     rifle's fore-end, a carry handle, or under a barrel.
   - **Staff** (optional, instead of the two grips): one long pole, the whole haft
     of a hammer, polearm or great sword. Either hand can hold it anywhere along
     it, and a **hold point** on it marks where the lower hand usually is.
   - **Sling point:** where it hangs when sheathed. It defaults to the middle of
     the main grip.
   - The weapon's true size is set here, once, for every figure.

## Clipping (rulings)

1. **One hand:** the hand's pole lies along the weapon's main grip pole, through
   its middle. The weapon's up arrow is turned toward the hand's front arrow.
   With a point instead of a pole, only the points meet and the weapon keeps
   pointing the hand's front way.
2. **Two hands, two grips:**
   - The main hand holds the main grip as in ruling 1.
   - The weapon then turns about the main grip until the support grip is as close
     as it can get to the other hand.
   - The roll comes from the main hand's front arrow.
   - Which hand is the main one: the one the pose names. By default it is the hand
     nearer the main grip's end of the line between the two hands.
   - Example: the owner's picture of a Yeoman with a heavy flamethrower has one
     hand on the top carry handle and the other on the rear grip.
3. **Two hands, staff:** the staff's line runs through both hand points (the best
   fit when they don't lie exactly on a line). It slides along the line so the
   hold point sits at the lower hand, and rolls by the lower hand's front arrow.
4. **Does the pose fit the weapon?** Compare the distance between the hands with
   the distance between the weapon's grips. A staff takes any distance up to its
   length.
   - If the support grip ends up more than **0.3"** from its hand, the pose
     cannot hold that weapon two-handed. The owner can change this margin in the
     fitting room.
   - A two-handed weapon then goes to another pose that fits. If no pose fits,
     the weapon stays sheathed, as now (020b "unheld").
   - A one-handed weapon needs only a free hand with a mark.
5. **Choosing the pose:**
   - A unit can have **any number of poses** (models.json lists them, with free
     names). The game takes the pose that fits the drawn set best, in this order:
     1. a pose the owner pinned to that item or kind;
     2. the pose that holds the most drawn weapons;
     3. the pose with the smallest grip error;
     4. the first listed.
   - Pinning is done in the fitting room. The existing `"with"` (for example
     machine armour) still picks a different figure.
6. **Sheathed:** the sling point goes on the sheath mark, with the weapon's main
   pole along the sheath pole. The second item on the back crosses the first, as
   now.
7. **Nudge:** for each pose and weapon the owner may save a small extra offset on
   top of the clipped result, for odd cases. The fitting room shows when a nudge
   is in use. This is the only per-pair setting left.
8. **Saved** in the private fits file, under a new format version:
   - marks per figure pose and per weapon, nudges and pins;
   - the 020b placements are not read any more, but are left in the file untouched;
   - as before: `user://` in builds, never in the rules hash.

## Fitting room (redone)

1. **Figure tab:** pick a unit and pose.
   - Click on the model's surface to put a hand or sheath mark there.
   - Drag the pole's end to set its direction, and drag the front arrow.
   - Number fields, mirroring left and right, and copying marks to another pose.
2. **Weapon tab:** pick a weapon, shown alone and large.
   - Set its main grip, support grip or staff, hold point, sling point, up arrow and
     size the same way: click on its surface, then drag the ends.
3. **Try tab:**
   - Pick a unit, pose and any loadout. The weapons clip live, and both drawn sets
     can be switched.
   - Each hand shows its gap to its grip in inches: green when it fits, red when
     it doesn't.
   - Here you pin a pose to an item or kind, mark "cannot hold", and set a nudge.
4. **Missing list:** which poses have hands without marks, and which weapons have
   no grip marks. Also, for every unit, which of its weapons no pose can hold
   two-handed. That is the list of models to ask for, with the gap for each, so
   the owner can hand it to whoever makes the new models.
5. Changes save at once, with undo and redo, as in 020b.

## Starting marks

To begin with, derive marks for every current pose and weapon:
- hand points from the 020 hand markers;
- weapon grips from the 020b fits, where those put a weapon in a hand.
Then check and fix them so that the figures used in the 020b rounds look at
least as good as they do now.

**Report the pairs you couldn't make look right.** Don't tune them by eye with
nudges: the owner will get better posed models, especially for the Mechanised
Heavy Infantry.

## Tests (lean)

- One hand: a grip pole ends on the hand pole, up arrow toward front.
- Two grips: the support grip ends as close as it can get to the other hand. A
  grip distance too far apart makes "cannot hold".
- Staff: the line runs through both hands, with the hold point at the lower hand.
- Pose choice: a pin wins, then the most held weapons.
- The old file still loads.
- Use hand-built marks in tests, no meshes.

## Done when

- The test command in `CLAUDE.md` passes with public data only, and without
  `assets/glbModels/`.
- In the fitting room, with the private models, you have marked and checked at
  least:
  - a Yeoman with a rifle, a heavy flamethrower and a sword;
  - a Lieutenant with a pistol and a great hammer;
  - a Trench Cleric with a polearm.
  Screenshots of both drawn sets are in the notes folder.
- The report (under about 40 lines) includes the models-to-request list from the
  Missing list, and ends with a "How to test by hand" list.

## Out of scope

Animations, hand bones or bending fingers, new meshes, other factions.
