class_name ChanceEncounterRule
extends ReserveRule
## Chance Encounter: no model starts on the table. Each warband splits into
## two equal groups, the odd model in the second. In turn 1 only the first
## group comes in, all of it; in turn 2 the second, all of it (the turn-1
## models activate as well). Each is placed when activated, wholly in its own
## zone, touching the table edge, more than 1" from enemies.


func _init() -> void:
	id = &"chance_encounter"
	label = "Chance Encounter"


func group_hint() -> String:
	return "Two equal groups; an odd model goes in the second. The first group comes in during turn 1, the second during turn 2."


func group_names() -> PackedStringArray:
	return PackedStringArray(["Turn 1", "Turn 2"])


func group_error(state: GameState, player: int, second: Array[int]) -> String:
	var total: int = state.match_state.warbands[player].size()
	var wanted: int = total - total / 2
	if second.size() != wanted:
		return "Chance Encounter: the groups must be equal, the odd model in the second: put %d of %d models in the turn 2 group (you have %d)." % [wanted, total, second.size()]
	return ""


func all_reserves() -> bool:
	return true


func available(state: GameState, player: int) -> Array[int]:
	var result: Array[int] = []
	var t: int = state.turn.turn
	if t < 1:
		return result
	var m: MatchState = state.match_state
	for each: Variant in m.reserves[player]:
		if t >= 2 or not m.wave_two[player].has(each):
			result.append(int(each))
	return result


func compulsory(state: GameState, _player: int) -> bool:
	return state.turn.turn <= 2


func place_error(state: GameState, player: int, _entry: int, _zone: int, position: Vector3, radius: float) -> String:
	var m: MatchState = state.match_state
	var zone: DeploymentZone = m.scenario.zones[m.zones[player]]
	if not zone.contains_base(Vector2(position.x, position.z), radius):
		return "The model must be placed wholly within your zone (%s)." % zone.name
	if not touches_edge(state, position, radius):
		return "The model must touch the table edge."
	return ""


func areas(state: GameState, player: int, _zone: int) -> Array[PackedVector2Array]:
	var m: MatchState = state.match_state
	return [m.scenario.zones[m.zones[player]].polygon] as Array[PackedVector2Array]
