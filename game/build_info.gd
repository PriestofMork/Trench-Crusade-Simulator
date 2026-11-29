class_name BuildInfo
extends RefCounted
## The build id (brief 019): "<yyyy-mm-dd>-<short git hash>", written to
## res://build_id.txt by tools/build_windows.ps1 for the export only (the file
## is gitignored and removed after the export). Run from the editor or a
## checkout there is no file and the id is "development". Shown on the start
## screen and compared in the online lobby before the rules data.

const FILE: String = "res://build_id.txt"
const DEVELOPMENT: String = "development"


static func id() -> String:
	if not FileAccess.file_exists(FILE):
		return DEVELOPMENT
	var text: String = FileAccess.get_file_as_string(FILE).strip_edges()
	return text.left(64) if text != "" else DEVELOPMENT
