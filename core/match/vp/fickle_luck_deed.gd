class_name FickleLuckDeed
extends GloriousDeed
## Fickle Luck (brief 026): a warband spends 2 or more blood markers to
## penalise one success roll of an enemy model (ROLL_CHOICE_MADE of the
## blood marker choice, made by the roller's opponent).

const PROVIDER: StringName = &"blood"
const MARKER: StringName = Markers.BLOOD
var markers: int = 2


func _init() -> void:
	label = "Fickle Luck"
	meaning = "Spend 2 or more blood markers on one success roll of an enemy model."


func observe(state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	if event.kind != GameEvent.Kind.ROLL_CHOICE_MADE or event.data.get("provider", &"") != PROVIDER or event.roll == null:
		return
	var request: RollRequest = event.roll.request
	var roller: ModelState = state.get_model(request.actor_id)
	if request.kind != RollRequest.Kind.SUCCESS or roller == null or roller.player == event.player:
		return
	var keys: Array = event.data.get("keys", [])
	var amounts: Array = event.data.get("amounts", [])
	var blood: int = 0
	for i: int in mini(keys.size(), amounts.size()):
		if keys[i] == MARKER:
			blood += int(amounts[i])
	if blood >= markers:
		complete(match_state, event.player, "Spent %d blood markers on a roll of model %d." % [blood, roller.id], events)
