# 020: Miniature models

## Goal

Models on the table are drawn as miniatures holding the weapons they carry, instead
of plain cylinders. New Antioch first. Rules do not change: the cylinder stays the
rules shape, and this is drawing only.

Read `CLAUDE.md`, `docs/design.md`, "Keep testing lean" in `docs/tasks/README.md`
first.

## What there is

`assets/glbModels/` (gitignored, private; never commit anything from it):
- `Units/`: one mesh each, 45,000 to 64,000 triangles, scaled so the figure is about
  1 unit tall (Mechanised 1.32), no bones, no base. Some have pose variants:
  plain, `-2h-melee`, `-2h-ranged`. `Yeoman.obj` and `Shocktrooper.obj` have no
  textures.
- `Armory/`: one mesh per weapon or item, about 24,000 triangles, scaled so the
  longest side is about 1 unit. Some files serve several items (`Rifle-Bolt-Action-&-
  Sniper`, `Flamer-Heavy-&-Normal`, `Knife-&-Bayonet`).
- Nothing says where the hands are or how big anything really is.

## Rulings

1. **Figure setup:** each unit pose gets a small Godot scene in
   `assets/glbModels/setup/` (private): the mesh at the right size and facing, plus
   `Marker3D` nodes named `RightHand`, `LeftHand`, `Back` and `Hip`. Each weapon
   gets one too: the mesh at the right size, with its origin at the grip and its
   forward direction set. The owner can open and adjust these in the Godot editor.
   Re-running any setup tool never overwrites a scene that already exists.
2. **First guess:** set size, facing and markers yourself by rendering the meshes
   and looking at them. A figure's height without base: 1.5" for a 25 mm base, 1.7"
   for 32 mm, 2.0" for 40 mm. Weapons in proportion to the figure.
3. **Which figure:** one mapping file (`data/private/models.json`): unit id to its
   pose scenes, item id to its weapon scene. Choose the pose from the items' tags:
   a two-handed ranged weapon uses `2h-ranged`; otherwise a two-handed melee weapon
   uses `2h-melee`; otherwise plain. A Lieutenant in Machine Armour uses
   `Mechanized-Heavy-Lieutenant`. If a pose is missing, use the plain one; if a unit
   has no figure at all, draw the cylinder as now.
4. **Where items go:** the main weapon in the right hand, a second one-handed weapon
   or shield in the left hand, other weapons on the back or hip. Items with no mesh
   show nothing. If a body already has a weapon sculpted in its hands, say so in the
   report and do not attach a second one there.
5. **Base:** a plain round base of the rules size with a coloured rim for the player,
   under every figure. The selection ring, labels, dimming and highlights work as
   now, on the figure instead of the cylinder.
6. **Down** lies on its side, tilt on slopes as now. Out of Action is not drawn. A
   toggle shows the rules cylinders instead of figures (the existing debug cylinder
   toggle may grow into this).
7. **Speed:** use Godot's automatic levels of detail, shared meshes, and the rule
   that heavy meshes cast no shadow (give each figure one cheap shadow instead).
   Ten figures a side on Relic Hunt must add no more than about 5 ms to a frame on
   this PC. If it does, make lighter copies of the meshes with a tool; never change
   the owner's files.
8. **Build and online:** the Windows build includes the figures. Figures are not
   part of the rules-data hash, so a missing figure never blocks an online game.
9. **Public clone:** with `assets/glbModels/` missing, the game draws cylinders and
   all tests pass.

## Tests (lean)

- Pose choice from items; weapon placement choice; missing figure falls back.

## Done when

- The test command in `CLAUDE.md` passes with public data only.
- The New Antioch Vanguard warband shows figures with their weapons in a match.
- Screenshots of every unit and pose with a typical loadout are in the shared notes
  folder, so the owner can see what needs adjusting.
- `git status` shows nothing from `assets/glbModels/` or `data/private/`.
- The report (under about 40 lines) lists: units and items with no mesh, poses that
  look wrong, the frame time before and after, and a "How to test by hand" list.

## Out of scope

Animations, other factions, painting or editing the meshes, base toppers.
