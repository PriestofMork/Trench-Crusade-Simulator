class_name TakeAndHoldVp
extends VpSource
## Take and Hold (brief 026, ruling 5; docs/rules/random-scenarios.md): the
## objective markers set up before deployment (ObjectiveMarkers). At the end
## of turn "turn" (3), "turn_vp" (3) VP per marker a player controls; at the
## end of the game, "end_vp" (5) VP per marker.

var turn: int = 3
var turn_vp: int = 3
var end_vp: int = 5


func _init() -> void:
	label = "Markers"
	meaning = "3 VP per marker held at the end of turn 3; 5 VP per marker at the end of the game."


func configure(settings: Dictionary, source: String, errors: PackedStringArray) -> void:
	turn = int_setting(settings, "turn", turn, 1, source, errors)
	turn_vp = int_setting(settings, "turn_vp", turn_vp, 0, source, errors)
	end_vp = int_setting(settings, "end_vp", end_vp, 0, source, errors)
	meaning = "%d VP per marker held at the end of turn %d; %d VP per marker at the end of the game." % [turn_vp, turn, end_vp]


func end_of_turn(state: GameState, match_state: MatchState, events: Array[GameEvent]) -> void:
	if state.turn.turn == turn:
		_score(state, match_state, turn_vp, "end of turn %d" % turn, events)


func end_of_game(state: GameState, match_state: MatchState, events: Array[GameEvent]) -> void:
	_score(state, match_state, end_vp, "end of the game", events)


func _score(state: GameState, match_state: MatchState, each: int, when: String, events: Array[GameEvent]) -> void:
	for i: int in match_state.markers.size():
		var controller: int = ObjectiveMarkers.controller(state, i)
		if controller != -1 and each > 0:
			MatchFlow.award(state, controller, each, id, "%s holds marker %d (%s)" % ["Player %d" % (controller + 1), i + 1, when], events)
