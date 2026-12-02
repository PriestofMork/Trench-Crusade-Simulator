# Task briefs

One file per piece of work, numbered in order. A brief is written in the planning
thread and implemented in its own execution session.

## Starting an execution session

Open a new session in this folder and say:

> Implement `docs/tasks/NNN-name.md`. Read `CLAUDE.md` and `docs/design.md` first.

## Keep testing lean

The project owner play-tests every brief by hand. Automated checks are there to
catch rule mistakes cheaply, not to prove every case.

- **GUT tests:** one short test per rule behaviour and its main edge. No exhaustive
  combinations, no long scripted games, no timing checks, no tests of layout or
  styling. Prefer small hand-built states over the big test table.
- **Capture tools** (`tools/capture_*.gd`, scripted clicks with screenshots): do not
  write new ones and do not run them, unless the brief explicitly asks. Instead, end
  the report with a short "How to test by hand" list: what to click and what should
  happen.
- **Test data:** only what the brief needs. Do not build generators or large
  fixtures.
- Run the full GUT suite once at the end, not repeatedly.
- **No user guides:** do not write how-to docs or walkthroughs unless the brief
  explicitly asks. The "How to test by hand" list in the report is enough.

## What a session reports back

- What was built, and the test output.
- Anything in the brief that turned out wrong or impossible.
- Anything out of scope it noticed but did not do.

## Status

| Brief | Status |
|---|---|
| `001-project-skeleton.md` | Done |
| `002-select-and-move.md` | Done |
| `003-indicator-and-friendly-models.md` | Done |
| `004-height-part-1.md` | Done |
| `005-turns-rolls-dash.md` | Done |
| `006-height-part-2.md` | Done |
| `007-charge-melee-retreat.md` | Done |
| `008-line-of-sight.md` | Done |
| `008b-charge-corrections-and-down.md` | Done |
| `008c-charge-planning-on-demand.md` | Done |
| `008d-split-main.md` | Done |
| `009-attacks.md` | Done |
| `010-weapon-keywords.md` | Done |
| `010b-model-keywords.md` | Done |
| `011-units-items-abilities.md` | Done |
| `012-complete-match.md` | Done |
| `013-new-antioch-core.md` | Done |
| `013b-items-as-tag-lists.md` | Done |
| `014-blast-and-scatter.md` | Done |
| `015-online-multiplayer.md` | Done |
| `016-map-editor.md` | Done |
| `017-tts-map-import.md` | Done |
| `018-codebase-review.md` | Done |
| `019-windows-build.md` | Done |
| `020-miniature-models.md` | Done |
| `021-ground-shaping.md` | Ready |

## Planned next (not yet written)

In this order:

- 021b: generated trench walls (board, mud, bank), duckboards, ramp planks and the
  weathering shader, following the owner's reference notes in
  `assets/private/references/trench_generator/`. Textures from Poly Haven (CC0).
- 021c: map editor ease of use: new-map button, kit palette with pictures,
  click to place on the ground
- 022: warband builder in the game, for New Antioch
- 023: New Antioch special systems: Fireteams and Concentrated Attack, Hold Your
  Fire, mines (Combat Engineer), Fortify, Dug In, Field Shrine, Heavy Ballistic
  Shield, Binoculars
- 024 and on: the two-player scenarios, easiest first; each group of special rules
  in its own brief
- then: the campaign (Trauma, Promotions, Experience, Reinforcements, Exploration,
  Quartermaster), built on the warband builder
- unordered: import of Trench Companion warband exports, Heretic Legion
