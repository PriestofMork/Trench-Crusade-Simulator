class_name TunnelsRule
extends ReserveRule
## Tunnels: two equal groups, the odd model in the first. The second group
## are reinforcements: from turn 1 one may come in on its player's go,
## placed within 6" of that player's own tunnel marker and more than 1" from
## enemies; it cannot Dash in that activation. Those not placed by the end
## of turn 3 are Out of Action. INFILTRATOR models must deploy more than 8"
## from the enemy tunnel marker.

const TUNNEL_REACH: float = 6.0
const INFILTRATOR_GAP: float = 8.0
const COLLAPSE_TURN: int = 3


func _init() -> void:
	id = &"tunnels"
	label = "Tunnels"


func group_hint() -> String:
	return "Two equal groups; an odd model goes in the first. The second group comes in through your tunnel."


func group_names() -> PackedStringArray:
	return PackedStringArray(["Deploys normally", "Through the tunnel"])


func group_error(state: GameState, player: int, second: Array[int]) -> String:
	var total: int = state.match_state.warbands[player].size()
	if second.size() != total / 2:
		return "Tunnels: the groups must be equal, the odd model in the first: put %d of %d models in the tunnel group (you have %d)." % [total / 2, total, second.size()]
	return ""


func available(state: GameState, player: int) -> Array[int]:
	if state.turn.turn > COLLAPSE_TURN:
		return [] as Array[int]
	return super(state, player)


func place_error(state: GameState, player: int, _entry: int, _zone: int, position: Vector3, radius: float) -> String:
	var tunnel: Vector3 = state.match_state.tunnels[player]
	var gap: float = Vector2(position.x, position.z).distance_to(Vector2(tunnel.x, tunnel.z)) - radius - ObjectiveMarkers.radius()
	if not Within.inches(gap, TUNNEL_REACH):
		return "A tunnel reinforcement must be placed within 6\" of your tunnel marker."
	return ""


func no_dash() -> bool:
	return true


func collapse_turn() -> int:
	return COLLAPSE_TURN


func late_placement_error(state: GameState, player: int, position: Vector3, radius: float) -> String:
	var m: MatchState = state.match_state
	if not m.tunnel_placed[1 - player]:
		return ""
	var tunnel: Vector3 = m.tunnels[1 - player]
	var gap: float = Vector2(position.x, position.z).distance_to(Vector2(tunnel.x, tunnel.z)) - radius - ObjectiveMarkers.radius()
	if Within.inches(gap, INFILTRATOR_GAP):
		return "Tunnels: it must be more than 8\" from the enemy tunnel marker."
	return ""


func areas(state: GameState, player: int, _zone: int) -> Array[PackedVector2Array]:
	var tunnel: Vector3 = state.match_state.tunnels[player]
	return [circle(Vector2(tunnel.x, tunnel.z), TUNNEL_REACH + ObjectiveMarkers.radius())] as Array[PackedVector2Array]
