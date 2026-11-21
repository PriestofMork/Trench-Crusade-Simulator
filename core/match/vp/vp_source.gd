class_name VpSource
extends RefCounted
## One way of scoring victory points (ruling 3 of brief 012;
## docs/rules/scenarios.md): a small rule registered by name (VpRegistry)
## that scenarios list with their settings. A source scores in any of three
## places, each a hook that does nothing by default:
## - observe(): on an event, as it happens (MatchFlow shows it every event
##   of every command, in order), to score at once or record what happened;
## - end_of_turn(): at the end of each turn, after the morale checks;
## - end_of_game(): after the last turn's end-of-turn VP.
## A source keeps nothing itself (the same configured object serves every
## copy of the state): what it must remember goes in MatchState.scratch_of(id),
## which undo snapshots copy. It scores through MatchFlow.award().

var id: StringName = &""
## As shown: "Objectives", "Sniper".
var label: String = ""
## What it scores for, in one line.
var meaning: String = ""


## Reads the settings of the scenario's entry ({"source": id, ...}); a bad
## one adds the reason (naming `source`) to `errors`.
func configure(_settings: Dictionary, _source: String, _errors: PackedStringArray) -> void:
	pass


func observe(_state: GameState, _match_state: MatchState, _event: GameEvent, _events: Array[GameEvent]) -> void:
	pass


func end_of_turn(_state: GameState, _match_state: MatchState, _events: Array[GameEvent]) -> void:
	pass


func end_of_game(_state: GameState, _match_state: MatchState, _events: Array[GameEvent]) -> void:
	pass


## A whole number setting of at least `minimum`, or `fallback` when missing.
static func int_setting(settings: Dictionary, key: String, fallback: int, minimum: int, source: String, errors: PackedStringArray) -> int:
	if not settings.has(key):
		return fallback
	var value: Variant = settings[key]
	if not (value is int or value is float) or float(value) != floorf(float(value)) or int(value) < minimum:
		errors.append("%s: \"%s\" must be a whole number of at least %d." % [source, key, minimum])
		return fallback
	return int(value)
