# 021c: Straight trench lines, ramps with a preview, better duckboards

## Goal

The owner can lay trenches as straight lines and clean bends, place a ramp and see
exactly how it will look before it is made, and get duckboards that look right in
wide holes and can be placed by hand.

Read `CLAUDE.md`, `docs/design.md`, "Keep testing lean" in `docs/tasks/README.md`,
and briefs 021 and 021b with their hand-over notes. The work is in
`addons/tc_map_editor/` (mainly `ground_sheet.gd`, `plugin.gd`, `map_dock.gd`) and
`game/views/trench/` (mainly `trench_layout.gd`).

## What other building games do (the owner asked for this; follow it)

- **City builders' road tools** (Cities: Skylines and its sequel): one tool, several
  modes: straight, curved, freehand. Hold a key to snap to 90° or set angle steps,
  snap onto existing roads, and show length and slope numbers on the line while
  drawing. The road is only built on the last click.
- **Theme park path tools** (Planet Coaster, Planet Zoo): a working height and a
  snap height, so a path stays level or climbs in even steps. Their weak point,
  which players complain about, is "terrain too uneven" refusals with no
  explanation, and paths that slope a little when the player expected them level.
  Lesson: show the height at both ends, and say why something cannot be built.
- **Trench placement in a war game** (Foxhole): a blueprint (a see-through ghost)
  that joins onto existing trenches by itself, a held key to stop the joining, and
  red when it cannot go there.
- **Wall and fence dragging in life sims and colony games:** click, drag, release
  for a straight piece; each click starts the next one from the last end.
- **What they share, and what this brief takes from them:**
  - a ghost of the finished result before anything changes;
  - numbers on the line (length, height, slope);
  - snapping that a held key turns off;
  - red with a reason when it cannot be built;
  - one undo step for the whole thing.

## Rulings

### 1. Line mode for the dragged brushes

1. Trench, Erase trench or ramp, Mound and the new Duckboard run (ruling 3)
   get a **Freehand / Line** switch in the dock. Freehand is today's brush.
2. **Line:**
   - Each click adds a corner. The ghost follows the mouse from the last corner.
   - Backspace removes the last corner, and Escape cancels.
   - Enter, a double click, or clicking the last corner again finishes the line.
   - Corners can be **rounded**, with a radius slider (0 for sharp, up to 6").
3. **Snapping, on by default** (hold Alt for none):
   - the direction snaps to 15° steps, measured from the table edges or, when
     joining a trench, from that trench;
   - the ends snap onto the middle line of an existing trench within about 1",
     so a new trench joins cleanly into a T or an L, as in brief 021b;
   - Shift snaps the direction to 90° only.
4. **Numbers while drawing:**
   - beside the current segment: its length in inches and its angle;
   - the total length of the line;
   - for a trench, the depth and wall style it will get.
5. **The preview is the real result:**
   - The line is laid on the ground for real while it is being drawn, as Ramp
     already does with `_lay_ramp`, including the brief 021b walls, so what you see
     is what you get.
   - Laid with a see-through tint until finished.
   - Finishing makes **one** undo step. Escape puts everything back as it was.
   - It must stay smooth while drawing (rebuild only what changed). If a long line
     cannot keep up, say in the report what you did.

### 2. Ramps placed with a preview

1. **The Ramp tool is click, move, click:**
   - The first click sets the foot of the ramp.
   - The ramp follows the mouse until the second click sets its top.
   - Escape cancels. Each end can be moved after that by dragging its handle.
   - Enter, or clicking the Make button in the dock, makes the ramp.
2. **The ghost shows:**
   - the finished ramp, with the brief 021b cross planks and the cut through the
     trench wall;
   - the height at each end;
   - the length, and the slope in degrees.
3. **Ramp ends:**
   - The ends snap onto the trench floor and the ground above, so the top meets the
     ground level. Alt turns this off.
   - Rotating the ramp in 15° steps works the same as line snapping.
   - The width is the trench width, as before.
4. **Red, with a reason in words**, when the ramp cannot be walked (steeper than
   the steep slope angle) or ends in mid-air or against a wall. It can still be
   made on purpose, since the owner may want a steep ramp.
5. Making it is one undo step. The finished ramp is the same ground data as today
   (heights and RAMP marks), so the rules and existing maps are unchanged.

### 3. Duckboards

1. **Wide floors get a deck.**
   - Where the trench floor is wider than about 4" (craters, pits, wide trench
     junctions), the planks cover the floor instead of following one middle line.
   - Leave a gap of about 0.4" to the walls, so the boards don't run into them.
   - Lay the deck in duckboard panels of the size the trench runs already use,
     side by side.
   - Turn the panels to the longest direction of the hole, with small random
     offsets and tilts from the map seed (brief 021b ruling 2), so it doesn't look
     like a grid.
   - Narrow trenches keep today's middle line.
   - Where a narrow run meets a deck, it ends on the deck without overlapping it.
2. **Hand-placed duckboard runs:**
   - A new **Duckboard run** tool, Freehand or Line, lays a run of planks along what
     you draw.
   - It works anywhere on trench floor, and also on open ground (the owner may want
     a walkway).
   - Runs follow the ground height. Where they cross a deck or an automatic run,
     the automatic boards make room.
   - Stored in the map JSON under `"trench"` as a list of polylines.
   - Drawing only: the rules never read them. They are part of the map, so both
     players see them, and old maps without them still load.
3. **Removing:** the existing "Remove duckboards" brush also removes hand-placed
   runs it touches. "Add duckboards" brings back the automatic ones.
4. **Overlaps:** the known odd overlaps where automatic runs meet may be tidied,
   but only as part of the deck work. No separate rewrite.

## Tests (lean)

- A line with two corners digs the same cells as painting along it with the brush,
  and is one undo step.
- Snapping: a direction near 45° becomes 45°, and an end near a trench's middle
  line lands on it.
- A ramp's ends snap to the two floor heights, and a ramp too steep is flagged.
- A wide floor gets deck planks and a narrow one a middle line. Hand runs
  round-trip through the map JSON. A map without them loads as before.

## Done when

- The test command in `CLAUDE.md` passes with public data only.
- On the Trench Field sample map, in the editor:
  - you have drawn a straight trench with a rounded bend that joins an existing one;
  - placed a ramp with the preview;
  - painted a crater, which gets a deck;
  - laid a hand duckboard run.
  Save the result to the map (it's public sample data) and put screenshots in
  the shared notes folder.
- The report (under about 40 lines) says what differs from this brief and gives
  the speed while drawing a long line. It ends with a "How to test by hand" list.

## Out of scope

- The kit palette, the new-map button and click-to-place pieces (now brief 021d).
- Curved trenches beyond rounded corners.
- Rules changes.
- Bunkers and dugouts.
