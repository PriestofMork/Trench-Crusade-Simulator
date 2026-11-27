class_name Scenario
extends RefCounted
## A scenario (ruling 2 of brief 012; docs/rules/scenarios.md): a data file
## in data/scenarios/ with the table size, the terrain table file it is
## played on, two deployment zones, its deployment rules, the number of
## turns, the terrain pieces that are objectives and the VP sources it
## scores, by name (VpRegistry) with their settings.
##
## Format:
## {"name", "table": {"width", "depth", "file"}, "zones": [two zones, see
##  DeploymentZone], "deployment": {"zone_roll_off": bool (default false: the
##  first player takes the first zone), "infiltrators_last": bool (default
##  true: the default deployment of scenarios.md)}, "turns",
##  "objectives": [{"name", "pieces": [terrain piece names of the table file]}],
##  "vp": [{"source": registry id, ...its settings}]}
## Everything about it is fixed once loaded; the state of a game is in
## MatchState.

const FOLDER: String = "res://data/scenarios"


## One objective: a name and the terrain pieces it is made of, as indices
## into the table file's "terrain" list (the order they are placed in).
class Objective:
	extends RefCounted
	var name: String = ""
	var piece_indices: PackedInt32Array = PackedInt32Array()


var id: StringName = &""
var name: String = ""
var path: String = ""
var table_width: float = 48.0
var table_depth: float = 48.0
var table_file: String = ""
## The table file, parsed (TableSetup format; its models are not used).
var table: Dictionary = {}
var zones: Array[DeploymentZone] = []
## Claim No Man's Land: a roll-off decides who picks a zone.
var zone_roll_off: bool = false
## Models whose keywords deploy last (INFILTRATOR) are placed after the
## others; false: they deploy normally (Claim No Man's Land).
var infiltrators_last: bool = true
var turns: int = 4
var objectives: Array[Objective] = []
## Configured VP sources, in scoring order (stateless; see VpSource).
var vp_sources: Array[VpSource] = []


## The scenario files of data/scenarios/, sorted.
static func files(folder: String = FOLDER) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	var names: PackedStringArray = DirAccess.get_files_at(folder)
	names.sort()
	for file: String in names:
		if file.get_extension() == "json":
			result.append(folder.path_join(file))
	return result


## The scenario with id `p_id` (its file name in data/scenarios/; brief 015:
## a match set-up names its scenario by id), or null with the reason. Only
## a plain id of one of those files is accepted, never a path.
static func by_id(p_id: String, errors: PackedStringArray) -> Scenario:
	var path: String = FOLDER.path_join("%s.json" % p_id)
	if not p_id.is_valid_ascii_identifier() or not files().has(path):
		errors.append("No scenario '%s'." % p_id.left(40))
		return null
	return load_file(path, errors)


## The scenario in `path`, or null with the reasons in `errors`.
static func load_file(path: String, errors: PackedStringArray, registry: VpRegistry = null) -> Scenario:
	if not FileAccess.file_exists(path):
		errors.append("%s: no such scenario file." % path)
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		errors.append("%s is not a JSON object." % path)
		return null
	var scenario: Scenario = parse(StringName(path.get_file().get_basename()), parsed, path, errors, registry)
	if scenario != null:
		scenario.path = path
	return scenario


## A scenario from parsed data (its table file read too), or null with the
## reasons (naming `source`) in `errors`.
static func parse(
	p_id: StringName, data: Dictionary, source: String, errors: PackedStringArray, registry: VpRegistry = null
) -> Scenario:
	if registry == null:
		registry = VpRegistry.standard()
	var before: int = errors.size()
	var scenario: Scenario = Scenario.new()
	scenario.id = p_id
	scenario.name = String(data.get("name", ""))
	if scenario.name == "":
		errors.append("%s: a scenario needs a \"name\"." % source)
	var table: Variant = data.get("table")
	if not table is Dictionary or not (table as Dictionary).has("file"):
		errors.append("%s: \"table\" must be {\"width\", \"depth\", \"file\"}." % source)
		return null
	scenario.table_width = float(table.get("width", 48.0))
	scenario.table_depth = float(table.get("depth", 48.0))
	if scenario.table_width <= 0.0 or scenario.table_depth <= 0.0:
		errors.append("%s: the table must have a positive width and depth." % source)
	scenario.table_file = String(table["file"])
	if not FileAccess.file_exists(scenario.table_file):
		errors.append("%s: the table file %s does not exist." % [source, scenario.table_file])
		return null
	scenario.table = TableSetup.load_file(scenario.table_file)
	if scenario.table.is_empty():
		errors.append("%s: the table file %s cannot be read." % [source, scenario.table_file])
		return null

	var zones: Variant = data.get("zones")
	if not zones is Array or (zones as Array).size() != 2:
		errors.append("%s: \"zones\" must list two deployment zones." % source)
	else:
		for i: int in 2:
			var zone: DeploymentZone = DeploymentZone.parse(zones[i], "%s, zone %d" % [source, i + 1], errors)
			if zone != null:
				scenario.zones.append(zone)

	var deployment: Variant = data.get("deployment", {})
	if not deployment is Dictionary:
		errors.append("%s: \"deployment\" must be an object." % source)
	else:
		scenario.zone_roll_off = bool(deployment.get("zone_roll_off", false))
		scenario.infiltrators_last = bool(deployment.get("infiltrators_last", true))

	var turns: Variant = data.get("turns", 4)
	if not (turns is int or turns is float) or int(turns) < 1 or float(turns) != floorf(float(turns)):
		errors.append("%s: \"turns\" must be a whole number of at least 1." % source)
	else:
		scenario.turns = int(turns)

	var names: Dictionary[String, int] = {}
	var terrain: Array = scenario.table.get("terrain", [])
	for i: int in terrain.size():
		var piece_name: String = String((terrain[i] as Dictionary).get("name", ""))
		if piece_name != "" and not names.has(piece_name):
			names[piece_name] = i
	var objectives: Variant = data.get("objectives", [])
	if not objectives is Array:
		errors.append("%s: \"objectives\" must be a list." % source)
	else:
		for i: int in (objectives as Array).size():
			var raw: Variant = objectives[i]
			var where: String = "%s, objective %d" % [source, i + 1]
			if not raw is Dictionary or not (raw as Dictionary).has("pieces"):
				errors.append("%s: an objective must be {\"name\", \"pieces\": [terrain piece names]}." % where)
				continue
			var objective: Objective = Objective.new()
			objective.name = String(raw.get("name", "Objective %d" % (i + 1)))
			for piece: Variant in raw["pieces"]:
				if not names.has(String(piece)):
					errors.append("%s: the table has no terrain piece named '%s'." % [where, piece])
					continue
				objective.piece_indices.append(names[String(piece)])
			if objective.piece_indices.is_empty():
				errors.append("%s: an objective needs at least one terrain piece." % where)
				continue
			scenario.objectives.append(objective)

	var sources: Variant = data.get("vp", [])
	if not sources is Array:
		errors.append("%s: \"vp\" must be a list of VP sources." % source)
	else:
		for i: int in (sources as Array).size():
			var raw: Variant = sources[i]
			var where: String = "%s, VP source %d" % [source, i + 1]
			if not raw is Dictionary or not (raw as Dictionary).has("source"):
				errors.append("%s: must be {\"source\": name, ...settings}." % where)
				continue
			var vp: VpSource = registry.create(StringName(String(raw["source"])))
			if vp == null:
				errors.append("%s: unknown VP source '%s'." % [where, raw["source"]])
				continue
			vp.configure(raw, where, errors)
			scenario.vp_sources.append(vp)
	if errors.size() > before:
		return null
	return scenario


## The number of terrain pieces its table places.
func terrain_count() -> int:
	return (table.get("terrain", []) as Array).size()


## The glorious deeds among its VP sources, in order.
func deeds() -> Array[GloriousDeed]:
	var result: Array[GloriousDeed] = []
	for source: VpSource in vp_sources:
		if source is GloriousDeed:
			result.append(source as GloriousDeed)
	return result
