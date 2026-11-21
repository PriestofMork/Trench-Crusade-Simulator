# Task briefs

One file per piece of work, numbered in order. A brief is written in the planning
thread and implemented in its own execution session.

## Starting an execution session

Open a new session in this folder and say:

> Implement `docs/tasks/NNN-name.md`. Read `CLAUDE.md` and `docs/design.md` first.

## Checking in the running game

Capture tools (`tools/capture_*.gd`) are slow (all of them together take 15 to 20
minutes). A session runs only the tools for the area its brief touches, plus its
own new ones. All of them are run only when a brief asks for it.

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
| `010b-model-keywords.md` | Ready |

## Planned next (not yet written)

- 011: units, items and abilities as data (base profiles, armour and equipment,
  abilities on a registry like keywords), with a few real units kept in a private
  data folder and invented examples in the public one. No builder yet.
- 012: a complete match on the dummy scenario (`docs/rules/scenarios.md`): load two
  warbands, deploy, 4 turns, morale, game end, LEADER.
- 013: BLAST and SCATTER (area attacks, ground targets)
- 014: import the TTS models and show them on their bases
