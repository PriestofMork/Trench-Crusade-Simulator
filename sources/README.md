# Sources

Originals the game was built from, kept so a fresh clone has everything.
Godot ignores this folder (`.gdignore`); the game uses the processed copies
in `assets/` and `data/`.

- `models/` — the owner's model downloads as received (HL-Units, HL-Weapons,
  engineer-and-medic). The game uses the processed and rigged copies in
  `assets/glbModels/`.
- `trench-companion/trenchcompaniondatasnapshot-main/` — the Trench Companion
  data snapshot, the rules source. Import a faction with:
  `--snapshot=res://sources/trench-companion/trenchcompaniondatasnapshot-main/data`
  (or its absolute path) as in `tools/import_snapshot.gd`.
