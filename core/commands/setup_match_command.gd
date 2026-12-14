class_name SetupMatchCommand
extends Command
## Starts a match (brief 012) on a table whose terrain is the map's (brief
## 016: its terrain placed in GameMap.terrain_entries() order, nothing else):
## the scenario, the map and the two warbands (player 1's first), then
## deployment (Deployment.begin()). Each objective is the terrain piece of
## the map under the objective's point (GameMap.objective_indices()).
## Not undone, like the rest of set-up: undo goes back to the start of
## deployment.

var scenario: Scenario
var map: GameMap
var warbands: Array[Warband] = []


func _init(p_scenario: Scenario, p_map: GameMap, p_warbands: Array[Warband]) -> void:
	scenario = p_scenario
	map = p_map
	warbands = p_warbands.duplicate()


func validate(state: GameState) -> String:
	if state.match_state != null:
		return "A match is already set up."
	if state.turn.turn != 0:
		return "The game has already started."
	if scenario == null:
		return "No scenario."
	if map == null:
		return "No map."
	if warbands.size() != 2 or warbands[0] == null or warbands[1] == null:
		return "A match needs two warbands."
	for warband: Warband in warbands:
		if warband.size() == 0:
			return "Warband %s has no models." % warband.name
		for entry: Warband.Entry in warband.entries:
			if not state.rules.units.has(entry.unit_id):
				return "Warband %s: unknown unit '%s'." % [warband.name, entry.unit_id]
	if not state.models.is_empty():
		return "The table already has models; a match places its own."
	if state.terrain.size() != map.terrain_count():
		return "The table must hold exactly the map's %d terrain pieces (it has %d)." % [map.terrain_count(), state.terrain.size()]
	if (state.ground == null) != (map.shape == null) or (state.ground != null and not state.ground.same_as(map.shape)):
		return "The table's ground is not the map's."
	if not is_equal_approx(state.table_width, scenario.table_width) or not is_equal_approx(state.table_depth, scenario.table_depth):
		return "The table is %s\" × %s\"; the scenario needs %s\" × %s\"." % [state.table_width, state.table_depth, scenario.table_width, scenario.table_depth]
	if not is_equal_approx(map.table_width, scenario.table_width) or not is_equal_approx(map.table_depth, scenario.table_depth):
		return "The map %s is %s\" × %s\"; %s needs %s\" × %s\"." % [map.name, map.table_width, map.table_depth, scenario.name, scenario.table_width, scenario.table_depth]
	var entries: Array[Dictionary] = map.terrain_entries()
	for objective: Scenario.Objective in scenario.objectives:
		if GameMap.objective_indices(entries, objective.at).is_empty():
			return "The map %s has no terrain on objective \"%s\" at (%s, %s)." % [map.name, objective.name, MapCheck.num(objective.at.x), MapCheck.num(objective.at.y)]
	return ""


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var m: MatchState = MatchState.new(scenario, warbands)
	m.map = map
	var entries: Array[Dictionary] = map.terrain_entries()
	for objective: Scenario.Objective in scenario.objectives:
		var ids: PackedInt32Array = PackedInt32Array()
		for index: int in GameMap.objective_indices(entries, objective.at):
			ids.append(state.terrain[index].id)
		m.objective_pieces.append(ids)
	state.match_state = m
	events.append(GameEvent.new(GameEvent.Kind.MATCH_SET_UP, -1, -1, {"scenario": scenario.name, "random": scenario.random}))
	# Brief 026: a random scenario's parts are rolled first.
	if scenario.random:
		RandomSetup.begin(state, events)
	else:
		Deployment.begin(state, events)
	return events


## The scenario and the map by their ids (files in data/, which both
## computers have: the rules data check) and the warbands as their data.
func to_data() -> Dictionary:
	var warband_data: Array = []
	for warband: Warband in warbands:
		warband_data.append(warband.to_data())
	return {
		"type": "setup_match", "scenario": String(scenario.id) if scenario != null else "",
		"map": String(map.id) if map != null else "", "warbands": warband_data,
	}


static func from_data(r: DataReader) -> Command:
	var id: String = r.string_of("scenario")
	var map_id: String = r.string_of("map")
	var raw: Array[Dictionary] = r.dicts_of("warbands")
	if not r.ok():
		return null
	var errors: PackedStringArray = PackedStringArray()
	var scenario: Scenario = Scenario.by_id(id, errors)
	var map: GameMap = GameMap.by_id(map_id, errors)
	var rules: Ruleset = r.rules if r.rules != null else Ruleset.standard()
	var list: Array[Warband] = []
	for i: int in raw.size():
		var warband: Warband = Warband.parse(StringName("player_%d" % (i + 1)), raw[i], rules.units, rules.items, "Player %d's warband" % (i + 1), errors)
		if warband != null:
			list.append(warband)
	if scenario == null or map == null or list.size() != 2 or raw.size() != 2:
		r.error = "; ".join(errors) if not errors.is_empty() else "A match needs a scenario, a map and two warbands."
		return null
	return SetupMatchCommand.new(scenario, map, list)
