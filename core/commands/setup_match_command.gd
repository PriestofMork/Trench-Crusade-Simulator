class_name SetupMatchCommand
extends Command
## Starts a match (brief 012) on a table whose terrain is the scenario's (its
## pieces placed in the table file's order, nothing else): the scenario and
## the two warbands (player 1's first), then deployment (Deployment.begin()).
## Not undone, like the rest of set-up: undo goes back to the start of
## deployment.

var scenario: Scenario
var warbands: Array[Warband] = []


func _init(p_scenario: Scenario, p_warbands: Array[Warband]) -> void:
	scenario = p_scenario
	warbands = p_warbands.duplicate()


func validate(state: GameState) -> String:
	if state.match_state != null:
		return "A match is already set up."
	if state.turn.turn != 0:
		return "The game has already started."
	if scenario == null:
		return "No scenario."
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
	if state.terrain.size() != scenario.terrain_count():
		return "The table must hold exactly the scenario's %d terrain pieces (it has %d)." % [scenario.terrain_count(), state.terrain.size()]
	if not is_equal_approx(state.table_width, scenario.table_width) or not is_equal_approx(state.table_depth, scenario.table_depth):
		return "The table is %s\" × %s\"; the scenario needs %s\" × %s\"." % [state.table_width, state.table_depth, scenario.table_width, scenario.table_depth]
	return ""


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var m: MatchState = MatchState.new(scenario, warbands)
	for objective: Scenario.Objective in scenario.objectives:
		var ids: PackedInt32Array = PackedInt32Array()
		for index: int in objective.piece_indices:
			ids.append(state.terrain[index].id)
		m.objective_pieces.append(ids)
	state.match_state = m
	events.append(GameEvent.new(GameEvent.Kind.MATCH_SET_UP, -1, -1, {"scenario": scenario.name}))
	Deployment.begin(state, events)
	return events
