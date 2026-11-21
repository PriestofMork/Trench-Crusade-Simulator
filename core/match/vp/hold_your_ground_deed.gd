class_name HoldYourGroundDeed
extends GloriousDeed
## Hold Your Ground: the warband is the first in the game to pass a morale
## check (only the first: only_first()).


func _init() -> void:
	label = "Hold Your Ground"
	meaning = "Be the first warband in the game to pass a morale check."


func only_first() -> bool:
	return true


func observe(_state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	if event.kind == GameEvent.Kind.MORALE_RESULT and event.data.get("passed", false):
		complete(match_state, event.player, "The first warband to pass a morale check.", events)
