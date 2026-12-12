# 020e: Pose room — hand-made poses and shared hand markers

Replaces the automatic hold search of 020d (RigHolds, StanceChoice) with
poses the owner makes by hand, and rebuilds the fitting room around that.
Drawing only: the rules never read any of it.

## Decisions (owner)

1. **Five pose categories.** Every rigged model has at most one pose per
   category, and only for the categories its unit can carry:
   - `one_handed`: pistols, one-handed melee, flag, instrument, shields; also a
     two-handed melee weapon held in one hand (STRONG).
   - `pole`: two-handed melee of the polearm / great hammer kind.
   - `blade`: two-handed melee of the greatsword kind.
   - `ranged`: two-handed guns (rifles, shotguns, SMG, sniper rifle).
   - `heavy`: heavy guns (flamers, machine gun, grenade launcher, RPG).
   An item's category follows from its kind; `models.json` may name it
   (`"pose": "pole"`) where the kind does not tell (great hammer).
2. **Shared markers.** A category has one marker for the right hand and one
   for the left (a point, the vector through the fist, the knuckles'
   arrow), the same for every weapon in it. Each weapon has its own **fit**:
   where it sits relative to the markers, which the owner moves by hand.
3. **Both hands free.** A pose sets both arms; the weapon is placed through
   the right hand's marker and turned so its left marker points at the left
   hand. The gap between the left marker and the left hand is shown.
4. **The solver goes.** An unposed category shows the figure as sculpted
   with the weapon in the right hand.
5. **Shields** are placed per pose (on the left forearm's shield socket,
   nudged by the pose). **Sheathing** stays automatic (020d sockets).
6. A pose covers the arms, shoulders, spine and head. Legs stay as sculpted.

## Data (`figure_fits.json`, `"rigged"`)

```
"categories": {"ranged": {"right": HAND, "left": HAND}, ...},
"weapon_fits": {"Rifle": FIT, ...},            # weapon scene -> category frame (inches)
"figures": {"Lieutenant": {..., "poses": {"ranged": {
    "bones": {"RightUpperArm": [x, y, z, w], ...},   # local pose rotations
    "hands": {"Right": "fist", "Left": "support_palm"},
    "shield": FIT}}}}
```

Markers and fits that were never set are seeded from the 020c grip marks.

## Fitting room (rebuilt)

Two modes, Pose and Markers; model, category and weapon pickers.

- **Pose:** handles on each hand, elbow and shoulder, the chest and head
  (and the shield when one is shown). A hand drags its arm by IK; the elbow
  handle sets where the elbow points; the shoulder handle turns the
  clavicle; turning a hand turns the forearm with it. Finger poses per hand.
  Mirror buttons copy one arm onto the other. "Snap left hand" puts the left
  hand on its marker.
- **Markers:** all weapons of the category shown together, the picked one
  solid, the others as ghosts; handles on the two markers and the weapon.
- **Keys (Blender-like):** click a handle to pick it; G moves, R rotates;
  X, Y, Z lock the axis; click or Enter confirms, right-click or Esc
  cancels; Ctrl+Z / Ctrl+Shift+Z undo / redo. Middle-drag orbits,
  Shift+middle-drag pans, the wheel zooms; right-drag also orbits.
- Every confirmed change is saved at once.

## Out of scope

Static (unrigged) figure marks and the 020c weapon-mark editor; sockets stay
as they are; legs.
