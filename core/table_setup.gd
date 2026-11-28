class_name TableSetup
extends RefCounted
## Reads a table set-up (terrain and models) from a JSON data file and turns it
## into the commands that build it. Used by the game and by tests, so both see
## the same table.
##
## Format: {"map": map id (optional; brief 016), "terrain": [...], "models": [...]}.
## "map" names a GameMap (data/maps/): its terrain is placed first. Tables
## for play are maps now; a table file is a set-up for tests and the test
## table (a map plus models).
## Terrain: "center" [x, z], "size" [own x, height, own z], optional "base"
## (underside height), "turn" (degrees), "tag" (none, sheer, ladder,
## impassable), "shape" (box, ramp), "blocks_sight" (default true).
## and (brief 009) "cover_max_base_mm" (40, 50 or 60: the largest base it gives
## cover to; missing: every base size).
## Models (ruling 5 of brief 011): "player", "at" [x, y, z] (y is the floor
## height), "unit" (a UnitCatalog id) and "items" [item ids] it carries on
## top of its unit's pre-equipped ones; its base and profile come from the
## unit, so a model giving "profile", "base", "weapons", "equipment" or
## "keywords" is refused. Optional "name" (for messages), "markers"
## {"blood": 3} it is placed with (brief 010b), and "private": true for a
## model of a real unit from data/private/: placed only when asked for
## (include_private, the game) and skipped with a warning when that unit is
## missing (a fresh clone).

const TAGS: Dictionary[String, TerrainPiece.Tag] = {
	"none": TerrainPiece.Tag.NONE,
	"sheer": TerrainPiece.Tag.SHEER,
	"ladder": TerrainPiece.Tag.LADDER,
	"impassable": TerrainPiece.Tag.IMPASSABLE,
}
const SHAPES: Dictionary[String, TerrainPiece.Shape] = {
	"box": TerrainPiece.Shape.BOX,
	"ramp": TerrainPiece.Shape.RAMP,
}


## The parsed file, or an empty dictionary (with an error pushed) if it cannot be read.
static func load_file(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("TableSetup: cannot read %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("TableSetup: %s is not a JSON object" % path)
		return {}
	return parsed


## Commands that place the terrain, then (unless include_models is false) the
## models, in file order. Entries that cannot be read are left out, with the
## reason added to `errors`.
## Models marked "private" are left out unless `include_private`.
static func commands(
	data: Dictionary, include_models: bool = true, errors: PackedStringArray = PackedStringArray(),
	include_private: bool = false, units: UnitCatalog = null
) -> Array[Command]:
	if units == null:
		units = UnitCatalog.standard()
	var result: Array[Command] = []
	if data.has("map"):
		var map: GameMap = GameMap.by_id(String(data["map"]), errors)
		if map != null:
			result.append_array(map.commands())
	for entry: Dictionary in data.get("terrain", []):
		var center: Array = entry["center"]
		var size: Array = entry["size"]
		var place: PlaceTerrainCommand = PlaceTerrainCommand.new(
			Vector2(center[0], center[1]),
			Vector3(size[0], size[1], size[2]),
			deg_to_rad(float(entry.get("turn", 0.0))),
			float(entry.get("base", 0.0)),
			TAGS[String(entry.get("tag", "none"))],
			SHAPES[String(entry.get("shape", "box"))],
			bool(entry.get("blocks_sight", true))
		)
		place.cover_max_base_mm = int(entry.get("cover_max_base_mm", TerrainPiece.COVERS_EVERY_BASE))
		result.append(place)
	if not include_models:
		return result
	var models: Array = data.get("models", [])
	for i: int in models.size():
		var entry: Dictionary = models[i]
		var source: String = "Model %d (%s)" % [i + 1, String(entry.get("name", "unnamed"))]
		var place: PlaceModelCommand = model_command(entry, source, errors, include_private, units)
		if place != null:
			result.append(place)
	return result


## The command placing one model entry, or null: refused (the reason naming
## `source` added to `errors`), or a private model left out.
static func model_command(
	entry: Dictionary, source: String, errors: PackedStringArray, include_private: bool, units: UnitCatalog
) -> PlaceModelCommand:
	for key: String in ["profile", "base", "weapons", "equipment", "keywords"]:
		if entry.has(key):
			errors.append("%s has \"%s\": a model's profile, base and keywords come from its unit; give \"unit\" and \"items\"." % [source, key])
			return null
	for key: String in ["player", "at", "unit"]:
		if not entry.has(key):
			errors.append("%s has no \"%s\"." % [source, key])
			return null
	var unit_id: StringName = StringName(String(entry["unit"]))
	if bool(entry.get("private", false)):
		if not include_private:
			return null
		if not units.has(unit_id):
			push_warning("TableSetup: %s is skipped: its unit '%s' is private data, and data/private/ does not have it." % [source, unit_id])
			return null
	if not units.has(unit_id):
		errors.append("%s: unknown unit '%s'." % [source, unit_id])
		return null
	var items: Array[StringName] = []
	var raw_items: Variant = entry.get("items", [])
	if not raw_items is Array:
		errors.append("%s: \"items\" must be a list of item ids." % source)
		return null
	for item: Variant in raw_items:
		items.append(StringName(String(item)))
	var at: Array = entry["at"]
	var place: PlaceModelCommand = PlaceModelCommand.for_unit(int(entry["player"]), Vector3(at[0], at[1], at[2]), unit_id, items)
	place.markers = entry.get("markers", {})
	return place


## Builds the table from a file into `state`. Returns the errors of any
## commands that were rejected (empty if all went well).
static func apply_file(state: GameState, path: String, include_models: bool = true, include_private: bool = false) -> PackedStringArray:
	var errors: PackedStringArray = PackedStringArray()
	for command: Command in commands(load_file(path), include_models, errors, include_private, state.rules.units):
		var error: String = state.execute(command)
		if error != "":
			errors.append(error)
	return errors
