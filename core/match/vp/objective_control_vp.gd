class_name ObjectiveControlVp
extends VpSource
## Claim No Man's Land (ruling 4 of brief 012): at the end of each turn, "vp"
## (default 2) VP per objective of the scenario a player controls
## (Objectives.controller()).

var vp: int = 2


func _init() -> void:
	label = "Objectives"
	meaning = "VP per objective controlled at the end of each turn."


func configure(settings: Dictionary, source: String, errors: PackedStringArray) -> void:
	vp = int_setting(settings, "vp", vp, 0, source, errors)
	meaning = "%d VP per objective controlled at the end of each turn." % vp


func end_of_turn(state: GameState, match_state: MatchState, events: Array[GameEvent]) -> void:
	for i: int in match_state.objective_pieces.size():
		var controller: int = Objectives.controller(state, match_state.objective_pieces[i])
		if controller != -1 and vp > 0:
			MatchFlow.award(state, controller, vp, id, "%s controls %s" % [
				"Player %d" % (controller + 1), match_state.scenario.objectives[i].name
			], events)
