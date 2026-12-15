extends SceneTree
## Imports one faction from the Trench Companion data snapshot into
## res://data/private/ (brief 013; SnapshotImporter does the work). The
## output is private: data/private/ is gitignored and must stay so.
##
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tools/import_snapshot.gd -- \
##       --snapshot="res://sources/trench-companion/trenchcompaniondatasnapshot-main/data" --faction=fc_newantioch
##
## Optional --out=res://data/private (the default; anything outside
## data/private/ in the project is refused). Prints the import report and
## writes it to <out>/import_report_<faction>.txt.

const DEFAULT_OUT: String = "res://data/private"


func _init() -> void:
	var args: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else ""
	if not args.has("snapshot") or not args.has("faction"):
		printerr("Usage: -s tools/import_snapshot.gd -- --snapshot=<snapshot data folder> --faction=<faction id> [--out=res://data/private]")
		quit(2)
		return
	var out: String = String(args.get("out", DEFAULT_OUT))
	var report: SnapshotImporter.Report = SnapshotImporter.new().run(String(args["snapshot"]), String(args["faction"]), out)
	var text: String = report.text()
	print(text)
	if SnapshotImporter.output_error(out) == "":
		var file: FileAccess = FileAccess.open(out.path_join("import_report_%s.txt" % args["faction"]), FileAccess.WRITE)
		if file != null:
			file.store_string(text + "\n")
	quit(1 if not report.errors.is_empty() else 0)
