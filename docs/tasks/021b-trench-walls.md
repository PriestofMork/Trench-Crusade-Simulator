# 021b: Generated trench walls

## Goal

Painted trenches (brief 021) get walls, floor planks and ramp planks built
automatically along their edge, in the look the owner approved. Drawing only: the
rules shape of the ground does not change.

Read `CLAUDE.md`, `docs/design.md`, "Keep testing lean" in `docs/tasks/README.md` and
brief 021's hand-over note (`GameMap.shape.trench_outlines()`).

## Look and numbers

Follow `assets/private/references/trench_generator/BRIEF.md` sections 4 to 11 and
its `references/` pictures. It is the design spec for the looks. Where it differs
from this brief, this brief wins: painting, the ground and collision exist already
(its sections 2, 3 and 12 do not apply).

## Assets

- **Textures:** CC0 Poly Haven sets on this PC in
  `C:\Users\nikla\Desktop\Hexagonal Trench Tiles\Textures\` (`brown_mud_03`,
  `old_wood_floor`, `rough_wood`, `worn_corrugated_iron`, `rusty_corrugated_iron`,
  `hessian_230`). Make smaller copies (1K JPEG) for `assets/textures/trench/` with a
  licence note, at most about 15 MB in all. Download nothing.
- **Owner's meshes:** `assets/private/trench/TrenchBaseAssets/` (read its README).
  The sandbag model there may be from a paid pack: use it only from the private
  folder. Build an original sandbag row from code for the public project, and use
  the private one when it is present. Do not mix the two on one map.

## Rulings

1. Walls follow the trench outline by wall style: `board`, `mud`, `bank`. The style
   can change along one trench; the two walls meet cleanly.
2. Kinks and irregular corners (its section 7) may move the drawn wall by at most
   0.15" from the rules edge, so what the player sees still matches the rules.
   Everything random comes from the map (a seed stored in it), so both players see
   the same trench and it does not change between loads.
3. Duckboards follow the middle of a trench; a map can switch them off, and a brush
   in the editor removes or adds them. Ramps get cross planks.
4. Everything also works for trench depths other than 2": the metal and board parts
   scale by height, the boards and bags keep their size.
5. The walls are built in the editor (so the owner sees them while painting, rebuilt
   only where the paint changed) and in the game from the map JSON. They are never
   stored as meshes in the JSON.
6. Figures and bases must not visibly stick into walls when the rules allow the
   position: keep beams and bags that stand proud within what reads fine, and say
   in the report how far they reach over the rules edge.
7. **Speed:** a map with about 150" of board trench adds at most about 5 ms to a
   frame on this PC and loads in under 3 s. Share meshes, build in chunks, use
   simpler shapes far away. Report the figures.

## Tests (lean)

- The same map gives the same wall layout twice; walls stay within 0.15" of the
  outline; a style change splits the run at the right place.

## Done when

- The test command in `CLAUDE.md` passes with public data only.
- The Trench Field sample map shows all three styles, duckboards and a ramp, in the
  editor and in the game, and you have compared renders with the reference pictures.
- Screenshots are in the shared notes folder.
- The report (under about 40 lines) lists what differs from the reference look, the
  speed figures and a "How to test by hand" list.

## Out of scope

Rules changes, the editor palette (021c), bunkers and dugouts.
