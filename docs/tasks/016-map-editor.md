# 016: Map format, kit pieces and the map editor in Godot

## Goal

Maps are built in the Godot editor, not in the game. A map is an ordinary Godot
scene made of **kit pieces** (a model plus its rules shape, set up once),
**blockout blocks** (plain boxes and ramps) and **markers**. A plugin adds a few
tools and an **Export** button that writes the map as JSON, which is the only thing
the game loads. Later briefs import TTS maps and the owner's own models into this
same system; this brief builds it with a few simple placeholder pieces.

Read `CLAUDE.md`, `docs/design.md`, "Keep testing lean" in `docs/tasks/README.md`,
and `docs/rules/terrain.md`, `docs/rules/line-of-sight.md` and `docs/rules/attacks.md`
("Cover") for the tags a piece can carry.

## Rulings for this brief

Follow them, and restate them in your report.

1. **Map JSON** (`data/maps/<name>.json`, or `data/private/maps/` when it uses
   private pieces): table size, ground texture name, a list of placed pieces (kit
   id, position, rotation about the vertical axis, uniform scale), a list of
   blockout blocks (as today's terrain pieces: box or ramp, size, rotation, base
   height, tags), and optional notes. Maps do not store objectives or deployment
   zones: those come from the scenario, as now.
2. **Kit pieces:** each kit piece is a folder `assets/kit/<id>/` (public, own or
   free assets) or `assets/private/kit/<id>/` (private) with a Godot scene: the
   visual model, plus child **collision blocks** (the same box and ramp shapes, in
   the piece's own coordinates, with tags: sheer, ladder, impassable, see-through,
   cover base size). The plugin exports each kit piece to a small JSON next to it
   (`kit.json`) with its collision blocks. The game builds the rules terrain from
   `kit.json` and draws the visual scene. A placed piece's collision is its
   collision blocks moved, rotated and scaled with it.
3. **Placeholder kit:** make five simple public kit pieces with plain Godot meshes
   so the system can be used and tested now: a sandbag wall, a 3" ruined wall, a
   2-storey ruin with a ladder, a crater rim (a ring of low ramps), and a 6" × 6"
   platform with a ramp.
4. **Editor plugin** (`addons/tc_map_editor/`), active in the project:
   - Node types: `MapRoot` (table size, ground texture), `KitInstance` (picks a kit
     piece from a list and shows it), `BlockBox` and `BlockRamp` (blockout, with the
     tags as inspector properties).
   - Snapping helpers: move in 0.25" steps, rotate in 15° steps (Godot's own snap
     settings set to inches), and a hex snap mode for later trench tiles (a hex
     size setting; pieces snap to hex centres and 60° rotations).
   - **Rules view** toggle: draws all collision blocks as coloured translucent boxes
     (by tag) over the visuals, so missing or wrong collision is easy to see.
   - **Scenario overlay:** pick a scenario; its deployment zones and objective
     points are drawn on the table.
   - **Check:** lists problems: overlapping blocks, a piece with no collision,
     blocks floating above nothing, objective points with no terrain on them, a
     piece outside the table.
   - **Export map** writes the map JSON; **Export kit piece** writes `kit.json`.
5. **Ground:** the table is a flat ground plane with a texture by name from
   `assets/textures/ground/`. Add one CC0 ground texture from Poly Haven (keep its
   licence note in the folder) and a plain fallback.
6. **Game side:** the match and the test table load maps from the new format. The
   start screen lists maps; scenarios no longer name one fixed table. Convert the
   existing Claim No Man's Land table and the test table to the new format (pieces
   as blockout blocks), with no change in play.
7. **Security:** the game reads map and kit JSON only. Kit visuals are loaded from
   the local `assets/` folders by id, never from a path inside the JSON. For online
   play, the rules-data hash from brief 015 includes the map and kit JSON.
8. **Guide:** `docs/making-maps.md`, a short how-to for someone new to Godot: open
   the project in the editor, create a map scene, place kit pieces and blocks, use
   snapping, rules view and check, export, play it.

## Tests (lean)

- A placed kit piece's collision blocks end up where expected after move, rotate and
  scale.
- A map JSON round-trips; the converted Claim No Man's Land map gives the same rules
  terrain as before.
- Check finds an overlap and an uncovered objective.

## Done when

- The test command in `CLAUDE.md` passes with public data only, with the output.
- You have built one small map from the placeholder pieces in the editor, exported
  it, and played it in the game.
- `docs/making-maps.md` exists.
- Your report ends with a "How to test by hand" list.

## Out of scope

TTS import and the owner's models (brief 017), hex trench tile kit pieces (after
017), mounds and height-map ground, miniature models.
