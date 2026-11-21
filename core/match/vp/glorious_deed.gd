class_name GloriousDeed
extends VpSource
## A glorious deed (ruling 4 of brief 012; docs/rules/scenarios.md): detected
## from core events as they happen (observe()), worth "vp" (default 1) VP at
## the end of the game to each player who completed it. Each player can
## complete each deed once (assumption 3 of scenarios.md); only_first()
## deeds only the first player to do it in the game (Hold Your Ground).

var vp: int = 1


func configure(settings: Dictionary, source: String, errors: PackedStringArray) -> void:
	vp = int_setting(settings, "vp", vp, 0, source, errors)


## Whether only the first player to do it completes it.
func only_first() -> bool:
	return false


## Records that `player` did it (`text` says how), unless already done.
func complete(match_state: MatchState, player: int, text: String, events: Array[GameEvent]) -> void:
	if player < 0 or player > 1 or match_state.deed_done(id, player):
		return
	if only_first() and (match_state.deed_done(id, 0) or match_state.deed_done(id, 1)):
		return
	if not match_state.deeds.has(id):
		match_state.deeds[id] = [false, false]
	match_state.deeds[id][player] = true
	events.append(GameEvent.new(GameEvent.Kind.DEED_COMPLETED, player, -1, {
		"deed": id, "label": label, "text": text,
	}))


func end_of_game(state: GameState, match_state: MatchState, events: Array[GameEvent]) -> void:
	for player: int in 2:
		if match_state.deed_done(id, player) and vp > 0:
			MatchFlow.award(state, player, vp, id, "Glorious deed: %s" % label, events)


## The models of an event's cause and of the event itself, if they are enemies:
## [cause model, the model the event is about], or [] otherwise.
static func enemies_of(state: GameState, event: GameEvent) -> Array[ModelState]:
	var cause_id: int = int(event.data.get(Cause.CAUSE_ID, -1))
	var cause: ModelState = state.get_model(cause_id)
	var target: ModelState = state.get_model(event.model_id)
	if cause == null or target == null or cause.player == target.player:
		return []
	return [cause, target]
