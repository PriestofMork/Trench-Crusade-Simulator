# 020b: Fitting room for figures and weapons

## Goal

The owner can place every weapon on every figure by hand, quickly, and sees it
exactly as it will look in the game. A figure carries its ranged and its melee set
at the same time: one in the hands, the other sheathed.

Read `CLAUDE.md`, "Keep testing lean" in `docs/tasks/README.md` and brief 020's
hand-over note.

## Rulings

1. **Two sets:** a figure's items split into a ranged set (ranged weapons) and a
   melee set (melee weapons). A shield and HELD items belong to both. PISTOL
   weapons and items with both MELEE and RANGED tags count for whichever set is
   drawn. Exactly one set is drawn; the other is sheathed on the figure. Grenades
   show sheathed once they have a mesh.
2. **Which set is drawn:** ranged by default. Shoot draws ranged; Charge, Fight and
   free attacks draw melee; a figure in melee shows melee until it has left melee.
   The pose (`plain`, `2h-ranged`, `2h-melee`) follows the drawn set, so a figure
   with a rifle and a two-handed sword changes pose.
3. **Placement data:** for each item on a figure the game looks for the most exact
   placement saved and falls back step by step:
   1. this figure pose, this item, this slot;
   2. this figure pose, this kind of item (pistol, rifle, heavy gun, one-handed
      melee, two-handed melee, polearm, shield, carried item), this slot;
   3. the pose's hand, back and hip markers from brief 020.
   Slots: right hand, left hand, back, left hip, right hip. Each placement is a
   position, rotation and scale. A setting made for a kind therefore fits every
   item of that kind on that figure, and only odd ones need their own.
   Each item also has its own base placement (where its grip is, its true size),
   which applies to every figure.
4. **Saved as** one JSON file, `data/private/figure_fits.json`. It is never part of
   the rules-data hash and is included in the Windows build.
5. **Fitting room:** a screen opened from the start screen. Pick a unit, pose and
   loadout (free choice of items, or a saved warband's model). The figure can be
   turned and zoomed. Click an item, or pick it in a list, and:
   - move, rotate and scale it with on-screen handles, with the mouse, and with
     number fields; arrow keys nudge;
   - choose the slot;
   - choose where the change counts: **this item on this figure**, **this kind on
     this figure**, or **this item on every figure**;
   - copy the placement to another pose or unit, mirror left and right, reset, undo
     and redo;
   - switch between ranged drawn and melee drawn;
   - hide an item on this figure (for weapons sculpted on the body).
   The figure's own size and height on the base can be changed too.
   Saves at once; a match started afterwards uses it.
6. A list in the screen shows which unit, pose and kind combinations have no saved
   placement yet, so the owner can work through them.

## Tests (lean)

- The fallback order; which set is drawn after Shoot, Charge and leaving melee; pose
  follows the set.

## Done when

- The test command in `CLAUDE.md` passes with public data only, and without
  `assets/glbModels/`.
- You have fitted one unit with a two-handed ranged, a two-handed melee weapon and a
  pistol in the screen, with screenshots of both drawn sets in the notes folder.
- The report (under about 35 lines) ends with a "How to test by hand" list.

## Out of scope

Animations, new meshes, other factions' figures.
