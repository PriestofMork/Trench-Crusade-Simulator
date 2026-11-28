# 017: TTS map importer

## Goal

The owner's two Tabletop Simulator maps open in the map editor from brief 016, with
every piece where it was in TTS. Each distinct TTS model becomes a private kit
piece, so collision is set once per piece and reused by every map that uses it.

Read `CLAUDE.md`, `docs/design.md`, "Keep testing lean" in `docs/tasks/README.md`,
`docs/making-maps.md` and brief 016's hand-over note first.

## Inputs (all private, never committed)

- Saves: `assets/private/tts_maps/relic_hunt/TS_Save_678.json` (finished Relic
  Hunt map) and `assets/private/tts_maps/trench_tiles_wip/TS_Save_679.json`
  (unfinished, the owner's hex trench tiles).
- Measured facts: 1 TTS unit = 1 inch; Relic Hunt spans -24..24 on x and z (a 48"
  table); y is up. Relic Hunt has about 1,450 `Custom_Assetbundle` objects from 63
  distinct bundle URLs, 173 `BlockSquare` primitives, 35 `Custom_Model`. The WIP map
  has 161 bundles from 44 URLs, 40 `HandTrigger`, 10 `Custom_Model`, one
  `BlockRectangle`. Objects can have `ChildObjects` (attached parts).
- TTS cache on this PC: `C:\Users\nikla\Documents\My Games\Tabletop Simulator\Mods\`
  with `Assetbundles\*.unity3d` (file name = the URL with `:` `/` `.` removed, plus
  `.unity3d`), `Models\*.obj`, `Images\*`. Every bundle the saves use is cached.

## Rulings for this brief

Follow them, and restate them in your report.

1. **Tool:** `tools/tts_import.py` (Python) taking the save path, the TTS Mods folder
   and a map name as arguments; nothing about this PC hard-coded in committed code.
   It may use the UnityPy library (MIT licence) to read the cached asset bundles:
   install it with pip for the current user and note it in the tool's header.
2. **Kit pieces:** one per distinct asset (bundle URL or model URL), written to
   `assets/private/kit/tts_<short id>/` as a `.glb` with its textures, plus the kit
   scene from brief 016. Name the id from the TTS nickname where the asset has one
   (most common nickname), else from the URL hash. Re-running the tool reuses
   existing kit pieces and never overwrites collision the owner has set.
3. **Starting collision:** each new kit piece gets one box around its mesh, tagged
   `auto` (shown in a warning colour in the rules view and listed by Check), so the
   map is playable at once and the owner refines the shape. Flat pieces (height
   under 0.25") get a box with no tag issue.
4. **TTS primitives** (`BlockSquare`, `BlockRectangle`): imported directly as
   `BlockBox` blockout blocks at their size (measure the TTS primitive's base size
   once from the cache or by its known dimensions and note it), keeping their
   colour as a hint. They are often used as invisible platforms.
5. **Skipped:** `HandTrigger`, bags, tokens, cards, models of miniatures (anything on
   a round base that the owner placed as a figure), and light or range-marker
   spheres. Every skipped kind is counted in the import report. When unsure, import
   it and list it as "check".
6. **Transforms:** TTS uses Unity's left-handed axes; convert positions and
   rotations to Godot's right-handed axes so the map is not mirrored (check against
   a known asymmetric piece and say how you checked). Keep per-axis scale (TTS uses
   non-uniform scales such as 0.11 × 16.6 × 0.32): extend `KitInstance` and the map
   JSON with an optional per-axis scale; collision blocks scale with it. Pieces
   tilted more than 2° about x or z keep their tilt in the visual and are listed in
   the report (collision stays upright).
7. **Child objects:** attached children become separate placed pieces at their
   world transforms.
8. **Output:** a map scene and exported map JSON in `data/private/maps/` for each
   save: `relic_hunt` and `trench_tiles_wip`. Both open in the editor, pass Check
   apart from `auto` collision warnings, and can be played.
9. **Import report** (printed and saved next to the map): pieces imported per kit
   id with counts and the nickname, primitives, skipped objects by kind, tilted
   pieces, and anything that failed to extract.
10. **Performance:** the Relic Hunt map with about 1,450 pieces must stay smooth to
    play. Share meshes between instances (MultiMesh or instancing), and report the
    frame time on the table.

## Tests (lean)

- The transform conversion on a few hand-written TTS transforms (including a
  rotated, scaled piece) gives the expected Godot transform.
- A tiny invented save (two assets, one primitive, one skipped object) imports into
  the expected map JSON, without needing the TTS cache (mock the mesh step).

## Done when

- The test command in `CLAUDE.md` passes with public data only, with the output.
- Both maps imported; the report is in your report (summarised).
- Relic Hunt opens in the editor and is playable in the game.
- `git status` shows nothing from `assets/private/` or `data/private/`.
- Your report ends with a "How to test by hand" list, including how to refine one
  piece's collision.

## Out of scope

Setting real collision on the 63 pieces (the owner does that), the owner's Blender
exports, hex snapping for the trench tiles beyond what brief 016 built, miniature
models.
