# 020d: Rigged figures that pose to their weapons

## Goal

Figures are rigged models that bend to hold whatever they carry, the way action
games do it. The steps:
1. one standard skeleton;
2. a few stances per weapon class;
3. the main hand holds the weapon through a socket;
4. the off hand reaches by IK;
5. a small library of hand poses.

The owner never fits a weapon to a single model again: fixes go on a stance or a
weapon, and count for every figure.

Read `CLAUDE.md`, "Keep testing lean" in `docs/tasks/README.md`, briefs 020, 020b
and 020c with their hand-over notes, and `game/views/figures/`.

## How other games do it (follow this)

- **Standard humanoid skeleton**, with poses retargeted onto every character.
  This is Unity Humanoid, Unreal's Mannequin retargeting and Mixamo. In Godot it's
  `BoneMap` plus `SkeletonProfileHumanoid` at import.
- **One stance per weapon class**, chosen by what is drawn. Lyra calls these weapon
  animation layers, and Advanced Locomotion System calls them overlay states.
- **Main-hand socket:** the weapon's grip is attached to the hand bone (an Unreal
  socket, a `BoneAttachment3D` in Godot).
- **Off-hand IK:** the weapon carries a left-hand target, and a two-bone IK with an
  elbow hint puts the hand on it (Unreal hand IK, Unity Two Bone IK). In Godot that
  is `TwoBoneIK3D`.
- **Hand poses by grip type:** finger curls blended onto the finger bones.
- **Sockets for carried gear:** back, hips, thigh and forearm.

Godot 4.7.2 has all of these: `TwoBoneIK3D`, `BoneAttachment3D`, `BoneMap`,
`SkeletonProfileHumanoid`, `RetargetModifier3D`, and `SkeletonModifier3D` and its
subclasses. Use them rather than writing our own solvers, unless one fails a case.
If so, say so in the report.

## Rulings

1. **Rigged figures replace the old ones.**
   - A unit with a rigged model uses this system.
   - The static figures from 020 to 020c stay only as a stopgap for units that
     have no rig yet. They get no new work.
   - Once every unit has a rig, the old placement code goes in a later cleanup.
   - The 020c weapon marks carry over (see ruling 5). Its hand marks, nudges and
     pose choice do not.
2. **Rigs:**
   - Rigged models live in `assets/glbModels/rigged/` (private).
   - Each is imported with a `BoneMap` to `SkeletonProfileHumanoid`. Bones the
     profile doesn't know are kept but ignored.
   - The first rig is the owner's Lieutenant:
     `assets/private/rig_test/Lieutenant_rig.blend`. Its bones are named `hips`,
     `spine_lower`, `upper_arm.R`, `hand.L` and so on.
     - Export it to GLB with its deforming bones only. Leave out `hand_ik.*` and
       `elbow_pole.*`.
     - It has no finger bones, so its hands keep their sculpted shape.
   - A figure's size on the table comes from the unit's base and the 020b size
     setting, as now.
3. **Stances:**
   - **Storage:** a stance is a one-frame pose on the standard skeleton, kept as
     an animation in one stance library GLB that is retargeted onto every figure.
     It is made in Blender on the Lieutenant rig.
   - **First versions:** make them yourself in Blender from a script, the way the
     planning thread did (it set each arm by where its hand should be). The owner
     refines them by hand later.
   - **Stance by drawn set:**

     | Stance | Used for |
     |---|---|
     | `unarmed` | nothing held, or carried items only |
     | `pistol` | a pistol in the main hand |
     | `melee_1h` | a one-handed melee weapon |
     | `melee_1h_shield` | a one-handed weapon and a shield on the left forearm |
     | `pistol_melee` | a pistol and a one-handed melee weapon |
     | `rifle` | two hands on one line, rising forward (the planning thread's pose A) |
     | `heavy_hip` | heavy guns held low at the hip, the second hand on a carry handle or support grip |
     | `two_handed` | great weapons and polearms, held across the body |

   - **Which stance a weapon class takes** is a small table in data that the owner
     can change. A pin per item, for a weapon that should take another stance, is
     allowed.
4. **Holding a weapon (built once per pose, then frozen):**
   1. Apply the stance.
   2. Attach the weapon so its main grip mark sits in the main hand's grip
     socket, with its up arrow along the socket's up.
   3. Run `TwoBoneIK3D` on the off arm to the weapon's support grip, or to the
     staff's second hold point. The elbow hint comes from the stance.
   4. Apply the hand pose for each grip, if the figure has finger bones.
   5. Freeze the result. There is no cost per frame once a figure is posed. Pose
     again only when the drawn set changes.
   - **When the off hand can't reach** within 0.3" (the 020c margin, editable):
     - a two-handed melee weapon is held one-handed if the unit may, and is
       otherwise slung;
     - a two-handed gun is slung, and the figure takes the stance for its other
       set.
     - The fitting room lists every such case.
5. **Weapon data:**
   - Keep the 020c weapon marks: main grip, support grip, staff with its hold
     point, up arrow, sling point and size.
   - Each grip also names its **hand pose**: `fist`, `pistol_grip` (trigger finger
     out), `support_palm`, `strap` (shield) or `open`.
6. **Figure sockets** (the only per-figure marks), each a point and direction on a
   bone, set once per rigged model:
   - a grip socket in each hand, where the fist's hole is;
   - a shield socket on the left forearm;
   - back, left hip and right hip for sheathed items, and an optional thigh holster.
   Where a socket is missing, use a sensible default from the bone. The fitting
   room shows which sockets are still defaults.
7. **Hand pose library:** finger rotations per pose on the standard finger bones,
   made in Blender with the stances. Figures without finger bones skip this step.
8. **Fitting room becomes an armoury check.** Its tabs:
   - **Figure:** sockets, set by clicking on the model and dragging the direction.
   - **Weapon:** the 020c marks plus hand poses.
   - **Check:** any figure, loadout and drawn set, shown posed. It gives the IK
     reach error per hand and the stance used.
   - A list of every loadout from the warband data that can't be held, by unit,
     with the reason. That is the list for the modeller.
   - Stances are edited in Blender, not here. The screen has a button that reloads
     the stance library.

## Tests (lean)

- Stance choice per drawn set, and a pin wins.
- Socket alignment: a weapon's main grip ends at the socket, with up along up.
- IK on a small hand-built skeleton: the off hand reaches a target in reach, and
  an unreachable one gives a reach error and the fallback (held one-handed or
  slung).
- The old static figures still load for a unit without a rig.
- No meshes are needed in tests.

## Done when

- The test command in `CLAUDE.md` passes with public data only, and without
  `assets/glbModels/`.
- In the game, the rigged Lieutenant holds each loadout correctly in both drawn
  sets: a rifle, a pistol with a sword, a sword with a trench shield, a great
  hammer, a polearm and a heavy flamethrower. Screenshots are in the notes folder.
- The figure posed in a match costs nothing per frame. Report the time to pose
  one figure.
- The report is under about 40 lines. It includes:
  - a **rig spec for the modeller**: bone names, finger bones, rest pose, hollow
    fists, no unattached parts, scale;
  - how the owner edits a stance in Blender and reloads it;
  - and it ends with a "How to test by hand" list.

## Out of scope

- Rigging the other models: the owner orders those.
- Animation playback (walking, attacking).
- Other factions.
