class_name SaveGames
extends RefCounted
## Saved matches (ruling 10 of brief 015): a MatchRecord (set-up plus the
## command list) as JSON in user://saves/, for hot seat and online alike.

const FOLDER: String = "user://saves"
## A save bigger than this is not read.
const MAX_BYTES: int = 8 * 1024 * 1024


## Saves the match in `state`; the file's path, or "" on failure.
static func save(state: GameState) -> String:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path: String = FOLDER.path_join("%s_%s.json" % [stamp, String(state.match_state.scenario.id)])
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(JSON.stringify(MatchRecord.of(state), "\t", true, true))
	file.close()
	return path


## The saves there are, newest first.
static func files() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(FOLDER):
		return result
	var names: PackedStringArray = DirAccess.get_files_at(FOLDER)
	names.sort()
	names.reverse()
	for name: String in names:
		if name.get_extension() == "json":
			result.append(FOLDER.path_join(name))
	return result


## The record in the save at `path`, or {} with the reason in `errors`.
static func read(path: String, errors: PackedStringArray) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		errors.append("%s cannot be read." % path.get_file())
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		errors.append("%s is not a saved game." % path.get_file())
		return {}
	return parsed
