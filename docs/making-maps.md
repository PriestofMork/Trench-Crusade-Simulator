# Making maps

How to build a table for the game in the Godot editor. Written for someone new to
Godot; each step names the buttons to press. (Brief 016.)

## The idea in one paragraph

A map is an ordinary Godot scene. Its root is a **MapRoot** node (the table). Under it
you place **kit pieces** (a ready-made model whose rules shape was set up once) and
**blockout blocks** (plain boxes and ramps for anything the kit does not have). The
rules never look at the 3D models: they only see boxes and ramps with tags. When the
map is done you press **Export map**, which writes `data/maps/<map_id>.json`. That JSON
is the only thing the game loads. Objectives and deployment zones are not part of the
map; they come from the scenario you play on it.

1 Godot unit = 1 inch. The table runs from x = 0 to its width and from z = 0 to its
depth; the tabletop is at y = 0.

## 1. Open the project in the editor

1. Run `Godot/Godot_v4.7.2-stable_win64.exe` (the one without `_console`).
2. In the Project Manager, click **Import**, pick the `project.godot` file in the
   repository folder, then **Edit**.
3. Check that the plugin is on: **Project → Project Settings → Plugins**,
   "Trench Crusade map editor" should be ticked. A **TC Map** panel appears in the
   right-hand dock (next to Inspector/Node; click its tab if hidden).

Where things are in the editor: the **FileSystem** dock (bottom left) shows the
project's files; the **Scene** dock (top left) shows the nodes of the open scene; the
**Inspector** (right) shows the properties of the selected node; the big middle area
is the 3D view. Tutorials worth a look: the official "Your first 3D game" steps 1 and 2
for moving around the 3D view.

Moving the 3D view: hold the right mouse button and use W/A/S/D (fly), or middle-drag
to orbit, mouse wheel to zoom. Select a node and press **F** to frame it.

## 2. Create a map scene

1. **Scene → New Scene**, then in the Scene dock click **Other Node**, search
   `MapRoot`, **Create**.
2. Select the MapRoot. In the Inspector set:
   - **Map Id**: the file name, letters/digits/underscores (`ruined_village`).
   - **Map Name**: what the start screen shows.
   - **Table Width / Depth**: inches (48 × 48 for the scenarios we have).
   - **Ground**: `plain`, or a texture folder from `assets/textures/ground/`.
   - **Notes**: anything for other players.
3. **Scene → Save Scene As…** into `assets/maps/` (or `assets/private/maps/` if it uses
   private kit pieces, so it never reaches GitHub). Example: `assets/maps/trench_yard.tscn`
   is a finished sample to look at.

## 3. Place kit pieces

1. Select the MapRoot, click the **+** (Add Child Node) button in the Scene dock,
   search `KitInstance`, **Create**.
2. In the Inspector, click **Kit Id** and pick a piece from the list. The placeholder
   kit has `sandbag_wall`, `ruined_wall_3in`, `ruin_two_storey`, `crater_rim` and
   `platform_ramp`.
3. Move it with the gizmo (press **W**), turn it with **E** (only the green ring, the
   vertical axis). Scale (**R**) if you want it bigger (evenly, or along one axis). You can
   also type values in the Inspector under **Transform**.
4. **Ctrl+D** duplicates the selected piece. Rename nodes (double-click in the Scene
   dock) to something meaningful; the name shows in Check messages.
5. Plain **Node3D** nodes work as folders to keep the Scene dock tidy.

## 4. Blockout blocks

For anything the kit lacks (a hill, a ditch edge, a crate pile), add **BlockBox** or
**BlockRamp** children the same way. In the Inspector:

- **Size**: own x, height (y), own z, in inches. The node sits at the middle of the
  block's footprint, on its underside (so its y position is how high it floats).
- A **BlockRamp** rises along its own +x (the red gizmo arrow): low end at −x, full
  height at +x. Turn it to point the slope where it climbs.
- **Tag**: `None` (open terrain, its height decides how it is crossed), `Sheer`,
  `Ladder`, `Impassable` (see `docs/rules/terrain.md`).
- **See Through**: does not block line of sight.
- **Cover**: the largest base it covers (`docs/rules/attacks.md`, "Cover").
- **Group**: blocks with the same group name count as one terrain piece for objectives
  (a ruin made of a floor and four walls).

Only turn blocks about the vertical axis; Check reports a tilted one.

## 5. Snapping

The **TC Map** panel's **Snap** box (on by default) makes moved pieces and blocks land on
0.25" steps and 15° turns. **Hex snap** makes kit pieces jump to the centres of a hex
grid (neighbours **Hex size** inches apart) and 60° turns, for hex trench tiles later.
Untick Snap for fine placement.

Godot's own snap works too: in the 3D view's toolbar click the magnet (**Use Snap**,
or press **Y**), then **Transform → Configure Snap…** and set Translate Snap to 0.25
and Rotate Snap to 15. Since 1 unit is 1 inch, those are inches.

## 6. Rules view, scenario overlay and Check

- **Rules view** draws every collision block as a coloured translucent box over the
  models: green open, red sheer, yellow ladder, purple impassable, light blue
  see-through. Use it to spot a piece whose collision is missing or wrong.
- **Scenario overlay**: pick a scenario; its deployment zones (blue and red) and
  objective points (gold poles) are drawn on the table. An objective is the terrain
  piece standing on its point, so put a piece there.
- **Check** lists problems: blocks that overlap, a kit piece with no collision, a block
  floating above nothing, an objective point with no terrain on it, anything outside
  the table, tilted blocks or kit pieces (unless Keep Tilt is ticked), a KitInstance with no kit picked. With an
  overlay picked it checks that scenario's objectives, otherwise every scenario's.

## 7. Export and play

1. Save the scene (**Ctrl+S**), then press **Export map** in the TC Map panel. It
   writes `data/maps/<map_id>.json` (or `data/private/maps/` if any kit piece is private).
   Export refuses while there are hard problems (a tilted block, an empty Kit Id).
2. Run the game (**F5**, or the ▶ button top right). On the start screen choose
   **Local game**, pick a scenario, your map under **Map**, two warbands, **Start**.
3. Changed the map? Edit the scene, **Export map** again, restart the game.

Online, both computers need the same map and kit files: the lobby compares them and
lists any that differ.

## Making a kit piece

A kit piece is a folder `assets/kit/<id>/` (public: only your own or free assets) or
`assets/private/kit/<id>/` (private models, never committed) with:

- `<id>.tscn`: a scene whose root is a plain **Node3D**. Put the visual model under it
  (a child called `Visual` is a good habit; for an imported model, drag the `.glb` or
  `.obj` into the scene). Then add **BlockBox** / **BlockRamp** children that cover the
  model the way the rules should see it. They are drawn translucent while you edit
  the kit scene. Keep the scene's origin on the ground, roughly at the middle of
  the piece: that is the point a map places.
- `kit.json`: written by **Export kit piece** (TC Map panel) while the kit scene is
  open. Export again whenever you change its blocks.

To give it a display name, select the root, Inspector → **Add Metadata**, name
`kit_name`, type String. The id is the folder name: letters, digits, underscores.

The game reads only `kit.json` for the rules and loads the visual scene from your own
`assets/` folder by id; a map file never carries a path.

## Importing a Tabletop Simulator map (brief 017)

`tools/tts_import.py` turns a TTS save into a map. Everything it writes is private
(the TTS models belong to their makers): kit pieces in `assets/private/kit/tts_*/`,
the map scene, JSON and import report in `data/private/maps/`.

One-time set-up (UnityPy has no wheels for Python 3.14+ yet, so use 3.13):

```
py install 3.13
py -V:3.13 -m pip install --user UnityPy
```

Import (from the repository folder; the second argument is TTS's `Mods` folder,
usually `Documents\My Games\Tabletop Simulator\Mods`):

```
py -V:3.13 tools/tts_import.py assets/private/tts_maps/relic_hunt/TS_Save_678.json "<...>\Tabletop Simulator\Mods" relic_hunt --name "Relic Hunt"
```

Then open the editor once (or run Godot with `--headless --import`) so the new
models are imported. Options: `--table 48x48` (centred on TTS's origin),
`--ground-y` (the TTS height of the tabletop; found by itself otherwise),
`--ground` (ground texture). The report lists what became which kit piece, what was
skipped (hand zones, bags, tokens, marker spheres, the slab of tiles the TTS table is
built on), tilted pieces and anything to check.

What you get:

- **One kit piece per TTS model**, used by every map that has it. Re-running the tool
  (or importing another map with the same models) reuses it and never touches its
  scene or `kit.json`, so collision you set stays.
- **Starting collision**: one box around the model, marked **Auto**. It shows orange
  in the rules view, and Check lists each kit piece that still has one (overlaps
  between auto boxes are not listed). Flat pieces (floor tiles) get a plain box.
- **TTS blocks** (BlockSquare, BlockRectangle) become BlockBox blocks in their TTS
  colour; ones that were invisible in TTS are named `..._invisible`.
- **Tilted pieces** (planks lying down, a leaning ladder) have **Keep Tilt** ticked:
  the model is drawn tilted, the rules see the upright box around it.
- Pieces keep TTS's uneven scales (a plank stretched along one axis).

### Refining one piece's collision

1. In the FileSystem dock open `assets/private/kit/tts_<id>/tts_<id>.tscn`
   (the report and Check name the id; the Scene dock's root shows the TTS name).
2. Select the **AutoBox** node. Either reshape it (Inspector: **Size**, move it), set
   its **Tag**, and untick **Auto**; or delete it and add your own **BlockBox** /
   **BlockRamp** children as in "Making a kit piece" above.
3. Save (**Ctrl+S**) and press **Export kit piece** in the TC Map panel.
4. Open the map scene (`data/private/maps/relic_hunt.tscn`), press **Check**: that kit
   piece is no longer listed. Every placed copy uses the new collision; the map JSON
   does not need exporting again, since it names only the kit piece.

## Files

| What | Where |
|---|---|
| Map scenes (editor only) | `assets/maps/`, `assets/private/maps/`; imported TTS maps in `data/private/maps/` |
| Map JSON (what the game loads) | `data/maps/`, `data/private/maps/` |
| Kit pieces | `assets/kit/<id>/`, `assets/private/kit/<id>/` |
| Ground textures | `assets/textures/ground/<name>/albedo.jpg` (+ licence note) |
| Scenarios | `data/scenarios/` |
