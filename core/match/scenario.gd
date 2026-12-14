class_name Scenario
extends RefCounted
## A scenario (ruling 2 of brief 012; docs/rules/scenarios.md): a data file
## in data/scenarios/ with the table size, two deployment zones, its
## deployment rules, the number of turns, the objective points and the VP
## sources it scores, by name (VpRegistry) with their settings. Since brief
## 016 it names no table: it is played on any map (GameMap) of its table
## size, and each objective is the terrain piece of that map under the
## objective's point (GameMap.objective_indices()).
##
## Format:
## {"name", "table": {"width", "depth"}, "zones": [two zones, see
##  DeploymentZone], "deployment": {"zone_roll_off": bool (default false: the
##  first player takes the first zone), "infiltrators_last": bool (default
##  true: the default deployment of scenarios.md)}, "turns",
##  "objectives": [{"name", "at": [x, z]}],
##  "vp": [{"source": registry id, ...its settings}]}
## Everything about it is fixed once loaded; the state of a game is in
## MatchState.

const FOLDER: String = "res://data/scenarios"


## One objective: a name and the point on the table (x, z) whose terrain
## piece it is.
class Objective:
	extends RefCounted
	var name: String = ""
	var at: Vector2 = Vector2.ZERO


var id: StringName = &""
var name: String = ""
var path: String = ""
var table_width: float = 48.0
var table_depth: float = 48.0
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

## Brief 026 (random scenarios). "random": true in data: the match starts by
## rolling its parts (RandomSetup), which then make the scenario played.
var random: bool = false
## A scenario built from rolled parts (RandomScenario): the parts, as
## {"deployment", "battlefield", "victory", "deeds": [4 ids]}; empty otherwise.
var parts: Dictionary = {}
## The briefing lines shown for it.
var briefing: PackedStringArray = PackedStringArray()
## The reserve rule of its deployment (ReserveRules: &"tunnels", ...), or &"".
var reserve_rule: StringName = &""
## At the end of this turn a D6 is rolled; on 1-2 the game ends (0: none).
var end_roll_turn: int = 0
## Objective markers the players set up before deployment (Take and Hold), 0 for none.
var markers: int = 0
## How many of `zones` the players pick from (the first ones); the others
## only take reinforcements (Fog of War's North and South).
var zone_picks: int = 2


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
	var parsed: Variant = DataFile.read_object(path, errors)
	if parsed == null:
		return null
	var scenario: Scenario = parse(StringName(path.get_file().get_basename()), parsed, path, errors, registry)
	if scenario != null:
		scenario.path = path
	return scenario


## A scenario from parsed data, or null with the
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
	if not table is Dictionary:
		errors.append("%s: \"table\" must be {\"width\", \"depth\"}." % source)
		return null
	scenario.table_width = float(table.get("width", 48.0))
	scenario.table_depth = float(table.get("depth", 48.0))
	if scenario.table_width <= 0.0 or scenario.table_depth <= 0.0:
		errors.append("%s: the table must have a positive width and depth." % source)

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
	scenario.random = bool(data.get("random", false))

	var turns: Variant = data.get("turns", 4)
	if not (turns is int or turns is float) or int(turns) < 1 or float(turns) != floorf(float(turns)):
		errors.append("%s: \"turns\" must be a whole number of at least 1." % source)
	else:
		scenario.turns = int(turns)

	var objectives: Variant = data.get("objectives", [])
	if not objectives is Array:
		errors.append("%s: \"objectives\" must be a list." % source)
	else:
		for i: int in (objectives as Array).size():
			var raw: Variant = objectives[i]
			var where: String = "%s, objective %d" % [source, i + 1]
			var at: Variant = raw.get("at") if raw is Dictionary else null
			if not at is Array or (at as Array).size() != 2 or not MapBlock._is_number(at[0]) or not MapBlock._is_number(at[1]):
				errors.append("%s: an objective must be {\"name\", \"at\": [x, z]}." % where)
				continue
			var objective: Objective = Objective.new()
			objective.name = String(raw.get("name", "Objective %d" % (i + 1)))
			objective.at = Vector2(float(at[0]), float(at[1]))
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


## The glorious deeds among its VP sources, in order.
func deeds() -> Array[GloriousDeed]:
	var result: Array[GloriousDeed] = []
	for source: VpSource in vp_sources:
		if source is GloriousDeed:
			result.append(source as GloriousDeed)
	return result
