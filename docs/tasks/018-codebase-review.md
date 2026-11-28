# 018: Codebase review and structural cleanup

## Goal

Seventeen briefs were built by separate sessions, each adding to what came before.
The project now has about 21,000 lines in `core/`, 9,000 in `game/`, 6,600 in
`tools/`, 13,000 in `tests/` and an editor plugin. Before more features, review the
whole thing and improve the underlying structure: make it simpler, more consistent,
faster where it matters, and easier for the next sessions to build on. Behaviour
stays the same unless a finding is a real bug.

This brief has **two phases with a stop in between**.

## Phase 1: review (no code changes)

Read `CLAUDE.md`, `docs/design.md`, all of `docs/rules/`, `docs/tasks/README.md`
and skim the briefs, then read the code. Write a findings report to the shared notes
folder as `018-review.md`, and a short summary in your report. For each finding:
what and where (files), why it matters, the proposed change, its size (S/M/L), its
risk, and whether it changes behaviour.

Look at least at:

1. **Architecture against `docs/design.md`:** the hard rules in `CLAUDE.md`, the
   command/decision/event flow, registries (keywords, abilities, VP sources, loadout
   rules, tags): are they one consistent pattern or several similar ones? Places
   where a rule is special-cased instead of going through a registry or provider.
2. **Duplication and dead code:** parallel implementations of the same thing
   (geometry helpers, distance and "within" checks, data loading and validation,
   JSON parsing, error reporting), unused classes and functions, leftovers from
   rulings that were later withdrawn (for example brief 007's charge rules, the
   REGENERATE prompt, the old weapon and equipment files), temporary hooks that are
   now real.
3. **Consistency:** naming, file layout under `core/` and `game/`, how errors are
   reported, how data files are validated, how "within" and the 1" melee rule are
   measured everywhere (exactly 1" is within).
4. **Rules against `docs/rules/`:** code that disagrees with the rules files, and
   rules files that disagree with each other or with confirmed decisions recorded
   later. List them; do not decide rules yourself.
5. **Performance:** the slowest paths (reach field, charge routes, sight, blast,
   cover, map loading, test suite time) and the frame time on the Relic Hunt map
   (about 28 ms on this PC, mostly triangles: lanterns of 212k triangles each).
   Propose concrete improvements (for example mesh decimation or LOD in the TTS
   importer, caching, cheaper checks first).
6. **Game layer:** the mode controllers and session parts from brief 008d after
   later briefs added modes; `main.gd` size; UI code that should be split for the
   designer who will redo the look.
7. **Networking and data safety:** anything received or loaded that is not
   validated; any path from data files to loading code or resources.
8. **Tests:** slow tests, tests that test the same thing twice, tests of withdrawn
   rules, timing assertions, tests that would fail without private data.
9. **Docs drift:** `docs/design.md`'s decision table and the rules files against
   what is built; missing rows (for example the new keywords in `keywords.md`).
10. **Tools:** importers and capture tools that no longer work or are unused.

Then **stop** and report. The project owner and the planning thread decide which
findings to fix.

## Phase 2: fixes (only after approval)

When the planning thread sends the approved list, implement it in small commits,
each leaving all tests passing. No new features. Where a fix changes behaviour,
say so in the commit message and the report.

## Testing

Keep testing lean (see `docs/tasks/README.md`). One full GUT run at the end of
phase 2, with public data only. Deleting tests of withdrawn rules or duplicates is
fine; say which.

## Done when

- Phase 1: `018-review.md` exists and your report summarises the findings ranked by
  value, with a recommended set to fix.
- Phase 2: the approved fixes are committed, the test command in `CLAUDE.md` passes
  with public data only, and your report lists what changed and a short "How to test
  by hand" list for anything with visible effects.
