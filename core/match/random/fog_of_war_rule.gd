class_name FogOfWarRule
extends ReserveRule
## Fog of War: a starting group with more models than the reinforcements,
## every model on a base of 40mm or more in it. In turn 1 every
## reinforcement must come in: when one is activated a D6 picks its zone
## (1: the opponent picks; 2 North, 3 East, 4 South, 5 West; 6: its player
## picks), and it is placed wholly in that zone, touching the table edge,
## more than 1" from enemies.

const BIG_BASE_MM: int = 40
## The scenario's zones are West, East, North, South (parts.json): the zone
## for each D6 result, -1 for "a player picks".
const ZONE_FOR_ROLL: Array[int] = [-1, -1, 2, 1, 3, 0, -1]


func _init() -> void:
	id = &"fog_of_war"
	label = "Fog of War"


func group_hint() -> String:
	return "The starting group must have more models, and every model on a base of 40mm or more. Every reinforcement comes in during turn 1."


func group_names() -> PackedStringArray:
	return PackedStringArray(["Starting group", "Reinforcements"])


func group_error(state: GameState, player: int, second: Array[int]) -> String:
	var total: int = state.match_state.warbands[player].size()
	if total - second.size() <= second.size():
		return "Fog of War: the starting group must have more models than the reinforcements (%d against %d)." % [total - second.size(), second.size()]
	for entry: int in second:
		if base_of(state, player, entry) >= BIG_BASE_MM:
			return "Fog of War: every model on a base of 40mm or more must be in the starting group (%s)." % state.match_state.warbands[player].entries[entry].name
	return ""


func available(state: GameState, player: int) -> Array[int]:
	return super(state, player) if state.turn.turn == 1 else ([] as Array[int])


func compulsory(state: GameState, _player: int) -> bool:
	return state.turn.turn == 1


func rolls_zone() -> bool:
	return true


func place_error(state: GameState, _player: int, _entry: int, zone: int, position: Vector3, radius: float) -> String:
	var area: DeploymentZone = state.match_state.scenario.zones[zone]
	if not area.contains_base(Vector2(position.x, position.z), radius):
		return "The reinforcement must be placed wholly within the %s zone." % area.name
	if not touches_edge(state, position, radius):
		return "The reinforcement must touch the table edge."
	return ""


func areas(state: GameState, _player: int, zone: int) -> Array[PackedVector2Array]:
	if zone < 0:
		return [] as Array[PackedVector2Array]
	return [state.match_state.scenario.zones[zone].polygon] as Array[PackedVector2Array]
