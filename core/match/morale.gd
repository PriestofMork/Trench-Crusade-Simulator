class_name Morale
extends RefCounted
## Morale (ruling 9 of brief 012; docs/rules/morale.md), at the end of every
## turn after all activations (MatchFlow runs the checks in order):
## - a warband checks when half or more of its models are Down or Out of
##   Action, or when it is Shaken (it must check again the turn after);
## - the check is a 2d6 success roll of the warband through the roll
##   pipeline, with whatever modifiers apply (LEADER registers +1 die for
##   rolls with this CONTEXT; this file never names it). It has no rolling
##   model, so markers, which sit on models, are offered on it only if a
##   choice provider offers something for a roll with no model (none does);
## - success: nothing happens, and a Shaken warband stops being Shaken;
## - the first failure: the player chooses (MORALE_CHOICE) to be Shaken or to
##   flee; failing while Shaken: it flees. Fleeing loses the game at once.
## Shaken is the warband flag "all success rolls are risky"
## (WarbandState.ALL_SUCCESS_ROLLS_RISKY, a registered modifier provider).

## Context id on the request of a morale check.
const CONTEXT: StringName = &"morale"
const SHAKEN: StringName = WarbandState.ALL_SUCCESS_ROLLS_RISKY


static func is_shaken(state: GameState, player: int) -> bool:
	return state.warbands[player].has_flag(SHAKEN)


## Why `player`'s warband must check now ("3 of 5 Down or Out of Action",
## "Shaken"), or "" when it need not.
static func reason(state: GameState, player: int) -> String:
	var total: int = 0
	var out: int = 0
	for model: ModelState in state.models:
		# Brief 024: a model removed from the game (Law of Hell) no longer counts.
		if model.player != player or model.is_deployable() or model.removed:
			continue
		total += 1
		if model.down or not model.on_table():
			out += 1
	# Brief 026: reinforcements off the table count from the start (ruling);
	# those that never came in count as Out of Action.
	var reserve: Array[int] = Reserves.morale_counts(state, player)
	total += reserve[0]
	out += reserve[1]
	# Site of Worship (brief 023): each Field Shrine on the table counts as
	# extra standing models (Deployables.morale_bonus()).
	var bonus: int = Deployables.morale_bonus(state, player)
	total += bonus
	if total > 0 and out * 2 >= total:
		if bonus > 0:
			return "%d of %d Down or Out of Action (%d of them Field Shrine bonus)" % [out, total, bonus]
		return "%d of %d Down or Out of Action" % [out, total]
	if is_shaken(state, player):
		return "Shaken: it must check again"
	return ""


## The morale check of `player`'s warband (`why` from reason()).
static func check(state: GameState, player: int, why: String, events: Array[GameEvent]) -> void:
	events.append(GameEvent.new(GameEvent.Kind.MORALE_CHECK, player, -1, {
		"reason": "Morale check for %s: %s." % ["Player %d" % (player + 1), why], "why": why, "shaken": is_shaken(state, player),
	}))
	var request: RollRequest = RollRequest.success(player, -1, &"", false, "Morale check")
	request.context = {CONTEXT: true}
	request.on_resolved = _on_resolved
	RollPipeline.start(state, request, events)


static func _on_resolved(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var player: int = result.request.roller
	var shaken: bool = is_shaken(state, player)
	if result.is_success():
		if shaken:
			state.warbands[player].flags.erase(SHAKEN)
		events.append(GameEvent.new(GameEvent.Kind.MORALE_RESULT, player, -1, {
			"passed": true, "was_shaken": shaken, "text": "passed%s" % (": no longer Shaken" if shaken else ""),
		}))
		return
	events.append(GameEvent.new(GameEvent.Kind.MORALE_RESULT, player, -1, {
		"passed": false, "was_shaken": shaken, "text": "failed while Shaken: the warband flees" if shaken else "failed",
	}))
	if shaken:
		MatchFlow.flee(state, player, events)
		return
	TurnFlow.ask(state, PendingDecision.new(
		PendingDecision.Kind.MORALE_CHOICE, player,
		"The morale check failed: the warband becomes Shaken (every success roll of its models is risky; it checks again next turn), or it flees and loses."
	), events)


## Answers MORALE_CHOICE.
static func choose(state: GameState, player: int, flee: bool, events: Array[GameEvent]) -> void:
	state.pending = null
	if flee:
		MatchFlow.flee(state, player, events)
		return
	state.warbands[player].flags[SHAKEN] = true
	events.append(GameEvent.new(GameEvent.Kind.WARBAND_SHAKEN, player))
