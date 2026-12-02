# 021: Shaped ground in the rules and ground brushes in the map editor

## Goal

The table is no longer flat. A map can have hills, dents, mounds and trenches as
part of the ground, painted with brushes in the map editor, and the rules treat
them correctly. Brief 021b then dresses trench edges with generated walls; here the
ground is only a textured surface.

Read `CLAUDE.md`, `docs/design.md`, "Keep testing lean" in `docs/tasks/README.md`,
`docs/rules/terrain.md`, `docs/rules/movement.md`, `docs/rules/line-of-sight.md` and
"Cover" in `docs/rules/attacks.md` first.

## Rulings

1. **Ground grid:** a map may have a ground: one height per 0.25" cell corner, in
   inches, above or below 0. No ground means flat at 0, exactly as today, at no extra
   cost. Stored compactly in the map JSON and checked when loaded.
2. **Slope or wall:** between neighbouring points, ground up to the steep slope
   angle (70°) is a slope and is walked at its along-slope cost. Anything steeper is
   a wall, with the existing wall rules by its height (free crossing up to 1", open
   climb up to 3", sheer above that; drops and ledges likewise). Tune the painted
   trench edge so it is one clean wall, not a staircase of small steps.
3. **The ground is a floor like any other:** standing (half the base area), headroom,
   jumping gaps, falling, landing, ledges, climbing out, charging, contact across
   heights and deployment all work on it. A gentle slope counts as one floor for
   support. A model tilts on it, for drawing and for sight, using the ground around
   its base rather than a single cell.
4. **Sight:** the ground blocks sight. A model in a trench is hidden from models on
   the open ground except where a real line exists.
5. **Cover:** ground that rises at least 1/2" gives cover like a terrain piece: within
   1" of the target, at least partly between, and not the whole base visible. It
   covers every base size. Ground a model stands on does not cover it, but the wall
   of the trench it stands in does. The same goes for a defended obstacle.
6. **Pieces** (kit pieces and blocks) stay where the map puts them; the editor drops
   a newly placed piece onto the ground. A piece on a slope stays upright.
7. **Trench cells:** painting a trench lowers the ground and records for each cell
   that it is trench and which wall style it has (`board`, `mud` or `bank`), and which
   cells are ramp. The styles only matter to brief 021b, except `bank`: its edge is
   a 45° slope instead of a wall.
8. **Speed:** the first selection on a map and the movement area must not become
   slower on flat maps, and on a fully shaped 48" table they must stay close to
   today's figures for the test table. Report both. Sight checks stay inside the
   budgets in `docs/design.md`. Cheap rejects first.

## Editor

In the TC Map panel, active when a MapRoot is selected, painting directly in the 3D
view with a visible brush circle on the ground:
- **Raise, lower, smooth, flatten** (to the height where the stroke began) and **set
  height**: radius, strength and soft edge as sliders; holding Shift swaps raise and
  lower.
- **Trench:** drag to paint; width 2.7" by default (1" to 6"), depth 2" by default
  (0.5" to 4"), wall style. **Erase** restores the ground as it was before.
- **Mound:** drag to paint a rounded ridge or hill: width, height, steepness.
- **Ramp:** drag from low to high ground; width as the trench width. Makes an even
  slope between the two heights, cutting through a trench wall where it crosses.
- Godot undo and redo for every stroke. Painting stays smooth: only the changed
  part of the mesh is rebuilt.
- The rules view shows walls, slopes and ground that cannot be stood on in different
  colours. Check also lists pieces floating above or buried in the ground.
- Trench edges are drawn as straight, smoothed lines, not as cell steps. The rules
  may use the grid, but the two must agree to within about 0.15".

## Game

- Draws the ground with the map's ground texture, projected so walls do not stretch.
- Hover, movement area, path preview, zones and rings follow the ground.
- Deployment zones and objective points sit on it.

## Tests (lean)

- Walking up a slope costs the slope length; a trench edge is an open climb; falling
  in from 3" or more makes the injury roll; a ledge exists at the edge.
- A model in a trench is not seen across open ground, is seen from the edge, and
  gets cover from the wall.
- A map without ground behaves exactly as before; the ground round-trips in JSON;
  bad ground data is refused.

## Done when

- The test command in `CLAUDE.md` passes with public data only.
- One small public sample map with a trench system, a ramp, a crater and a hill,
  made with the brushes, plays in the game.
- The report (under about 45 lines) has the rulings as built, the speed figures,
  anything the rules files do not answer, and a "How to test by hand" list.

## Out of scope

Generated trench walls, duckboards and ramp planks (021b), editor palette and other
ease-of-use work (021c), dangerous and difficult terrain, caves or overhangs in the
ground.
