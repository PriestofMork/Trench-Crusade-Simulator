# 019: Shareable Windows build

## Goal

The owner can send a friend one zip that runs on Windows without Godot installed,
so they can play online together. No installer, no user guide.

Read `CLAUDE.md` and "Keep testing lean" in `docs/tasks/README.md` first.

## Rulings

1. **Export templates:** download the official Godot 4.7.2 export templates
   (`Godot_v4.7.2-stable_export_templates.tpz`) only from godotengine.org or the
   official `godotengine/godot` GitHub release, and install them where the Godot
   editor in `Godot/` expects them. The project owner has approved this download.
2. **Export preset:** a Windows Desktop preset (64-bit, embedded or separate PCK,
   your choice) that includes everything the game needs at runtime: `core/`,
   `game/`, `data/` including `data/private/`, `assets/` including
   `assets/private/`. Exclude `docs/`, `tests/`, `tools/`, `addons/gut/`, the map
   editor plugin, and `.import` leftovers that are not needed. `export_presets.cfg`
   stays gitignored (it is already).
3. **Private data in the build is intended** (the build is sent privately), but
   the build output folder must stay gitignored and nothing private is committed.
4. **Build script:** `tools/build_windows.ps1` runs the headless export with the
   console Godot in `Godot/` and writes `build/TrenchSim-<yyyy-mm-dd>-<short git
   hash>.zip`.
5. **Version:** the build id (date and short git hash) is shown on the start screen
   and compared in the online lobby; a mismatch is refused with both ids shown,
   before the rules-data hash check.
6. **Saves and settings** go to the user folder (`user://`), so they survive a new
   build.

## Done when

- The script produces the zip; unzipped into an empty folder outside the repo, the
  exe starts, a local game runs, and two copies of it host and join on 127.0.0.1.
- The test command in `CLAUDE.md` passes with public data only (one run).
- `git status` shows nothing from `build/` or the private folders.
- Your report (under about 30 lines) gives the zip size and the command to build.

## Out of scope

Installers, code signing, auto-update, other platforms, any guide.
