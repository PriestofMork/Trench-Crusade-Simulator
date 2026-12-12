class_name DarkBlessingAbility
extends Ability
## Dark Blessing (Wretched): when it is taken Out of Action, the nearest
## friendly model with ELITE and HERETIC on the table gets 1 blessing marker.
## On a tie its player chooses (OPTION_CHOICE, held as an Interrupt).

const ELITE: String = "ELITE"
const HERETIC: String = "HERETIC"


## Asks which of the nearest gets the marker.
class TieQuestion:
	extends Interrupt
	var candidates: Array[int] = []

	func copy() -> Resolution:
		var result: TieQuestion = TieQuestion.new()
		copy_into(result)
		result.candidates = candidates.duplicate()
		return result

	func begin(state: GameState, events: Array[GameEvent]) -> void:
		var model: ModelState = state.get_model(model_id)
		var decision: PendingDecision = PendingDecision.new(
			PendingDecision.Kind.OPTION_CHOICE, model.player,
			"Dark Blessing: the nearest ELITE HERETIC models are as near as each other. Which gets the blessing marker?"
		)
		decision.model_id = model.id
		for id: int in candidates:
			decision.options.append(Vector2i(id, 0))
			decision.option_labels.append("Blessing marker on model %d" % id)
		decision.on_choice = DarkBlessingAbility.on_choice
		TurnFlow.ask(state, decision, events)


func _init() -> void:
	super(&"dark_blessing", "Dark Blessing", "When it is taken Out of Action, the nearest friendly ELITE HERETIC model gets 1 blessing marker (a tie: its player chooses).")


func on_out_of_action(state: GameState, model: ModelState, events: Array[GameEvent]) -> void:
	var nearest: Array[int] = nearest_heretic_elites(state, model)
	if nearest.is_empty():
		return
	if nearest.size() == 1:
		bless(state, state.get_model(nearest[0]), events)
		return
	var question: TieQuestion = TieQuestion.new()
	question.model_id = model.id
	question.candidates = nearest
	Interrupt.push(state, question, events)


## The friendly ELITE HERETIC models on the table nearest `model` (several on a tie).
static func nearest_heretic_elites(state: GameState, model: ModelState) -> Array[int]:
	var result: Array[int] = []
	var best: float = INF
	for other: ModelState in state.models_on_table():
		if other.id == model.id or other.player != model.player or other.unit == null:
			continue
		if not other.unit.tags().has(ELITE) or not other.unit.factions.has(HERETIC):
			continue
		var gap: float = MeleeZone.gap(model, other)
		if gap < best - Within.SLACK:
			best = gap
			result = [other.id] as Array[int]
		elif absf(gap - best) <= Within.SLACK:
			result.append(other.id)
	return result


static func bless(_state: GameState, target: ModelState, events: Array[GameEvent]) -> void:
	var before: int = target.marker_count(Markers.BLESSING)
	target.set_markers(Markers.BLESSING, before + 1)
	events.append(GameEvent.new(GameEvent.Kind.MARKERS_GAINED, target.player, target.id, {
		"marker": Markers.BLESSING, "count": target.marker_count(Markers.BLESSING) - before, "reason": "Dark Blessing",
		"ability": &"dark_blessing",
	}))


static func on_choice(state: GameState, option: Vector2i, events: Array[GameEvent]) -> void:
	var target: ModelState = state.get_model(option.x)
	if target != null:
		bless(state, target, events)
	Interrupt.finish(state, events)
